#!/usr/bin/env python3
"""Make a seeded copy of Tucked's sources for screenshots. Never edits the checkout.

Usage: prepare.py <folder for the copy> mac|sim
"""
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys

SUPPORT = Path(__file__).resolve().parent
REPO = SUPPORT.parent.parent
SEED = Path.home() / "Documents/Dev Workstation/App Images/ASC Screenshots/Tucked/Seed/1.5.0/Capture"
SOURCES = ("BookmarkCollections", "BookmarkCollections.xcodeproj", "BookmarkCollectionsTests",
           "BookmarkCollectionsUITests", "BookmarkShareExtension", "TuckedWidgets", "Tucked.storekit")


def replace_once(path, old, new):
    text = path.read_text()
    if text.count(old) != 1:
        sys.exit(f"{path.name} changed. Update the seed hook in scripts/screenshots/prepare.py for:\n{old}")
    path.write_text(text.replace(old, new))


def isolate_mac(copy):
    project = copy / "BookmarkCollections.xcodeproj/project.pbxproj"
    for old, new in (
        ('"Tucked Testing"', '"Tucked Screenshots"'),
        ("com.loweffortapps.tucked.testing;", "com.loweffortapps.tucked.screenshots;"),
        ("com.loweffortapps.BookmarkCollections.Testing;", "com.loweffortapps.BookmarkCollections.Screenshots;"),
        ("SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;",
         'SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG TUCKED_MAC_SCREENSHOTS";\n\t\t\t\tLM_SKIP_METADATA_EXTRACTION = YES;'),
        ("A1E000000000000000000023 /* Embed Foundation Extensions */,", ""),
        ("A1E000000000000000000035 /* PBXTargetDependency */,", ""),
        ("3A9D7CD630D48E3000881FD0 /* PBXTargetDependency */,", ""),
    ):
        replace_once(project, old, new)
    # Keep Xcode's sandbox and selected-file settings. No provisioned capabilities.
    (copy / "BookmarkCollections/BookmarkCollections.entitlements").write_bytes(plistlib.dumps({}))


def patch(copy, platform):
    app = copy / "BookmarkCollections"
    # Nothing in this copy can sync: the app and Share both open the store without CloudKit.
    replace_once(app / "Data/ModelContainerFactory.swift",
                 "cloudKitDatabase: cloudKit ? .automatic : .none", "cloudKitDatabase: .none")
    runtime = app / "AppRuntimeConfiguration.swift"
    if platform == "mac":
        isolate_mac(copy)
        replace_once(runtime, "import Foundation",
                     'import Foundation\n#if !os(macOS) || !TUCKED_MAC_SCREENSHOTS\n#error("Use Mac screenshot Debug")\n#endif')
        replace_once(runtime, 'usesInMemoryStore = environment["XCTestConfigurationFilePath"] != nil || isUITesting',
                     "usesInMemoryStore = true")
    else:
        # Never run the simulator copy as a seeded Mac Testing app.
        replace_once(runtime, "import Foundation",
                     'import Foundation\n#if os(macOS)\n#error("Prepare the Mac screenshot copy instead")\n#endif')
    replace_once(runtime, "usesCloudKit = !usesInMemoryStore", "usesCloudKit = false")
    # No ten-item limit.
    replace_once(app / "Domain/BookmarkLimit.swift", "static var isEnabled: Bool {",
                 "static var isEnabled: Bool {\n        if true { return false }")
    # Seed on every launch, including a tap on the app icon.
    entry = app / "BookmarkCollectionsApp.swift"
    replace_once(entry, "if let container, runtime.isUITesting {\n"
                 "            UserDefaults.standard.removeObject(forKey: LibraryViewMode.storageKey)\n"
                 "            Self.seedUITestLibrary(in: container.mainContext)",
                 "if let container {\n            try! ScreenshotFixture.seedIfEmpty(container.mainContext)")
    replace_once(entry, ".handlesExternalEvents(matching:",
                 ".defaultLaunchBehavior(.presented)\n        .handlesExternalEvents(matching:")
    shutil.copyfile(SUPPORT / "Fixture.swift", app / "ScreenshotFixture.swift")
    for name in ("Capture.json", "Previews.plist"):
        shutil.copyfile(SEED / name, app / name)


def main():
    if len(sys.argv) != 3 or sys.argv[2] not in ("mac", "sim"):
        sys.exit(__doc__)
    copy = Path(sys.argv[1]).resolve()
    copy.mkdir(parents=True, exist_ok=True)
    # Mirror current working sources, including uncommitted changes. Unchanged files stay put, so rebuilds are quick.
    subprocess.run(["rsync", "-a", "--delete", "--exclude", "xcuserdata",
                    *(str(REPO / name) for name in SOURCES), str(copy)], check=True)
    patch(copy, sys.argv[2])


if __name__ == "__main__":
    main()
