import SwiftUI

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(Storefront.self) private var storefront

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    PaywallHeader()

                    VStack(alignment: .leading, spacing: 16) {
                        PaywallFeatureRow(
                            symbol: "infinity",
                            title: "Unlimited bookmarks",
                            detail: "Links, images, and snippets. As many as you like."
                        )
                        PaywallFeatureRow(
                            symbol: "square.and.arrow.down",
                            title: "Save from any app",
                            detail: "The share sheet keeps working past ten."
                        )
                        PaywallFeatureRow(
                            symbol: "icloud",
                            title: "Everywhere you are",
                            detail: "Your collections sync across your devices."
                        )
                        PaywallFeatureRow(
                            symbol: "creditcard",
                            title: "One payment, no subscription",
                            detail: "Pay once. It stays unlocked."
                        )
                        PaywallFeatureRow(
                            symbol: "heart",
                            title: "Supports an independent developer",
                            detail: "Tucked is made by one person. Thank you."
                        )
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        TuckedTheme.cardBackground(colorScheme),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(TuckedTheme.cardBorder(colorScheme), lineWidth: 0.75)
                    }
                    .shadow(color: TuckedTheme.cardShadow(colorScheme), radius: 10, y: 4)

                    PaywallPurchaseSection()
                }
                .padding(24)
                .frame(maxWidth: 440)
                .frame(maxWidth: .infinity)
            }
            .background(TuckedTheme.canvasBackground)
            .navigationTitle("Tucked for Life")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .tint(TuckedTheme.accent)
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 520, minHeight: 640, idealHeight: 740)
        #endif
        .accessibilityIdentifier("paywall")
        .task {
            if storefront.product == nil {
                await storefront.load()
            }
        }
        .onChange(of: storefront.isUnlocked, initial: true) { _, unlocked in
            if unlocked { dismiss() }
        }
    }
}

private struct PaywallHeader: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                TuckedTheme.accent.opacity(colorScheme == .dark ? 0.34 : 0.22),
                                TuckedTheme.accent.opacity(0)
                            ],
                            center: .center,
                            startRadius: 8,
                            endRadius: 62
                        )
                    )
                    .frame(width: 124, height: 124)

                Image("TuckedMark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 76, height: 76)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.18 : 0.45), lineWidth: 0.75)
                    }
                    .shadow(color: TuckedTheme.accent.opacity(0.28), radius: 14, y: 6)
            }
            .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text("Ten Bookmarks Is Not Enough")
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                Text("You have things to tuck away. Keep tucking.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

private struct PaywallFeatureRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TuckedTheme.accent)
                .frame(width: 32, height: 32)
                .background(
                    TuckedTheme.accent.opacity(colorScheme == .dark ? 0.20 : 0.11),
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                )
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct PaywallPurchaseSection: View {
    @Environment(Storefront.self) private var storefront

    var body: some View {
        VStack(spacing: 14) {
            if let product = storefront.product {
                VStack(spacing: 4) {
                    Text(product.displayPrice)
                        .font(.title2.weight(.bold))
                    Text("One time. Yours forever.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else if storefront.isLoading {
                ProgressView()
            }

            if let errorMessage = storefront.errorMessage {
                Text(errorMessage)
                    .font(.subheadline)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            Button {
                Task { await storefront.purchase() }
            } label: {
                if storefront.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else {
                    Text("Unlock Tucked for Life")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(storefront.product == nil || storefront.isLoading)

            Button("Restore Purchases") {
                Task { await storefront.restorePurchases() }
            }
            .font(.subheadline.weight(.medium))
            .disabled(storefront.isLoading)

            Text("Your existing bookmarks stay put. You can still view, edit, and delete them. Deleting frees up room.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}
