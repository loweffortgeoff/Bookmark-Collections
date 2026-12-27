#!/usr/bin/env python3
"""Make a seeded copy of Tucked's sources for screenshots. Never edits the checkout.

Usage: prepare.py <folder for the copy>
"""
from pathlib import Path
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


def patch(copy):
    app = copy / "BookmarkCollections"
    # Nothing in this copy can sync: the app and Share both open the store without CloudKit.
    replace_once(app / "Data/ModelContainerFactory.swift",
                 "cloudKitDatabase: cloudKit ? .automatic : .none", "cloudKitDatabase: .none")
    # Mac shares its library folder with Tucked Testing, so keep the Mac library in memory.
    replace_once(app / "AppRuntimeConfiguration.swift", "        usesCloudKit = !usesInMemoryStore",
                 "        #if os(macOS)\n        usesInMemoryStore = true\n        #endif\n"
                 "        usesCloudKit = false")
    replace_once(app / "AppRuntimeConfiguration.swift", "let usesInMemoryStore: Bool", "var usesInMemoryStore: Bool")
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
    copy = Path(sys.argv[1]).resolve()
    copy.mkdir(parents=True, exist_ok=True)
    # Mirror current working sources, including uncommitted changes. Unchanged files stay put, so rebuilds are quick.
    subprocess.run(["rsync", "-a", "--delete", "--exclude", "xcuserdata",
                    *(str(REPO / name) for name in SOURCES), str(copy)], check=True)
    patch(copy)


if __name__ == "__main__":
    main()
