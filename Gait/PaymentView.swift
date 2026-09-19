import SwiftUI
import StoreKit

/// The tip jar. Consumables, no entitlement, nothing gated behind them.
///
/// Only "01" (Coffee) exists in App Store Connect. The code asked for "02" as
/// well for two years, but that product was never created, so StoreKit quietly
/// returned one result and the second button never appeared. Asking for it kept
/// a phantom in the source with nothing behind it.
///
/// The opaque id stays as accepted debt: it is live, and renaming it would mean
/// a new record for no user-visible gain.
let productIds = ["01"]

struct PaymentView: View {

    @Environment(\.dismiss) private var dismiss

    @State private var products: [Product] = []
    @State private var state: PurchaseState = .browsing
    @State private var updates: Task<Void, Never>?

    enum PurchaseState: Equatable {
        case browsing
        case purchasing(productID: String)
        case thanks
        case failed(String)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                SkyBackgroundView()

                ScrollView {
                    VStack(alignment: .leading, spacing: BrandMetrics.s5) {
                        if state == .thanks {
                            thanks
                        } else {
                            pitch
                            options
                            if case .failed(let message) = state {
                                failure(message)
                            }
                        }
                    }
                    .padding(BrandMetrics.s5)
                    .frame(maxWidth: BrandMetrics.contentMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Tip jar")
            .navigationBarTitleDisplayMode(.inline)
            .brandClearNavigationBar()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task {
            await loadProducts()
            // StoreKit delivers transactions that completed outside this view —
            // an interrupted purchase, a family-sharing grant, an Ask to Buy
            // approval. Without a listener they are never finished, and StoreKit
            // keeps redelivering them forever.
            updates = Task { await watchForTransactions() }
            await finishUnfinished()
        }
        .onDisappear { updates?.cancel() }
    }

    // MARK: - Pieces

    private var pitch: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s2) {
            Text("Gait is free, has no ads and no account.")
                .font(BrandType.sectionTitle)
                .foregroundStyle(BrandPalette.ink)
            Text("If it is useful to you, this is a way to say so. Nothing unlocks, and nothing changes in the app.")
                .font(BrandType.metricLabel)
                .foregroundStyle(BrandPalette.inkSecondary)
        }
    }

    @ViewBuilder
    private var options: some View {
        if products.isEmpty {
            // Also what a simulator run without a StoreKit configuration shows,
            // which is worth telling apart from a genuine outage.
            Text("The App Store is not reachable right now.")
                .font(BrandType.metricLabel)
                .foregroundStyle(BrandPalette.inkSecondary)
        } else {
            VStack(spacing: BrandMetrics.s3) {
                ForEach(products) { product in
                    TipButton(product: product,
                              isPurchasing: state == .purchasing(productID: product.id)) {
                        Task { await purchase(product) }
                    }
                }
            }
        }
    }

    private var thanks: some View {
        VStack(alignment: .leading, spacing: BrandMetrics.s3) {
            Image(systemName: "shoeprints.fill")
                .font(.largeTitle)
                .foregroundStyle(BrandPalette.mark)
            Text("Thank you.")
                .font(BrandType.display)
                .foregroundStyle(BrandPalette.ink)
            Text("That genuinely helps. Back to walking.")
                .font(BrandType.metricLabel)
                .foregroundStyle(BrandPalette.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(BrandMetrics.s5)
        .brandCard()
        .transition(.opacity)
    }

    private func failure(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.triangle")
            .font(BrandType.caption)
            .foregroundStyle(BrandPalette.inkSecondary)
    }

    // MARK: - StoreKit

    private func loadProducts() async {
        do {
            // Sorted by price so the smaller tip reads first.
            products = try await Product.products(for: productIds)
                .sorted { $0.price < $1.price }
        } catch {
            state = .failed("Could not reach the App Store.")
        }
    }

    private func purchase(_ product: Product) async {
        state = .purchasing(productID: product.id)
        do {
            switch try await product.purchase() {
            case .success(let verification):
                await credit(verification)
            case .userCancelled:
                state = .browsing
            case .pending:
                // Ask to Buy. The listener above picks it up if it is approved.
                state = .browsing
            @unknown default:
                state = .browsing
            }
        } catch {
            state = .failed("That purchase did not go through.")
        }
    }

    /// Only verified transactions count, and every one has to be finished or
    /// StoreKit redelivers it on every launch.
    private func credit(_ result: VerificationResult<StoreKit.Transaction>) async {
        switch result {
        case .verified(let transaction):
            await transaction.finish()
            withAnimation { state = .thanks }
        case .unverified(_, _):
            state = .failed("That purchase could not be verified.")
        }
    }

    private func watchForTransactions() async {
        for await result in StoreKit.Transaction.updates {
            await credit(result)
        }
    }

    /// Anything left over from a previous launch: an interrupted purchase, or a
    /// transaction the app never got round to finishing.
    private func finishUnfinished() async {
        for await result in StoreKit.Transaction.unfinished {
            if case .verified(let transaction) = result {
                await transaction.finish()
            }
        }
    }
}

private struct TipButton: View {
    var product: Product
    var isPurchasing: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(product.displayName)
                    .font(BrandType.metricLabel)
                Spacer(minLength: BrandMetrics.s3)
                if isPurchasing {
                    ProgressView()
                } else {
                    Text(product.displayPrice)
                        .font(BrandType.metricValue)
                }
            }
            .padding(.vertical, BrandMetrics.s2)
            .padding(.horizontal, BrandMetrics.s2)
        }
        .brandButton()
        .tint(BrandPalette.mark)
        .disabled(isPurchasing)
    }
}

#Preview {
    PaymentView()
}
