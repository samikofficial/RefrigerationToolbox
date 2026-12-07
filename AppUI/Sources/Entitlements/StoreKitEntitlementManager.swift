import Foundation
import StoreKit

/// Commercial access tier for UI-only feature gating (`03-storage-reports-and-catalog-spec.md` §6).
///
/// INVARIANT: `AccessTier` NEVER alters calculation solvers, operating envelopes, blockers,
/// warnings, `.fast` assumptions, or `data_sources` citations (`ENT-T01`, `RV-07`).
public enum AccessTier: String, Sendable, Hashable, Codable, CaseIterable {
    case free
    case pro
}

/// Product identifiers for StoreKit 2 Pro subscriptions / lifetime unlock.
public enum ProProductID: String, CaseIterable, Sendable {
    case monthly = "com.refrigerationtoolbox.app.pro.monthly"
    case yearly = "com.refrigerationtoolbox.app.pro.yearly"
    case lifetime = "com.refrigerationtoolbox.app.pro.lifetime"

    public static var allIDs: [String] {
        allCases.map(\.rawValue)
    }
}

/// Pure UI-level entitlement contract. Never imported by `CalculationCore`, `ReportEngine`, or `ProjectStore`.
public protocol EntitlementProvider: Sendable {
    func currentTier() async -> AccessTier
    var tierUpdates: AsyncStream<AccessTier> { get }
    func availableProducts() async throws -> [ProProductInfo]
    func purchase(productId: String) async throws -> AccessTier
    func restorePurchases() async throws -> AccessTier
}

public struct ProProductInfo: Sendable, Hashable, Identifiable {
    public let id: String
    public let displayName: String
    public let description: String
    public let displayPrice: String

    public init(id: String, displayName: String, description: String, displayPrice: String) {
        self.id = id
        self.displayName = displayName
        self.description = description
        self.displayPrice = displayPrice
    }
}

public enum EntitlementError: Error, Sendable, LocalizedError {
    case productNotFound(String)
    case purchasePending
    case userCancelled
    case verificationFailed

    public var errorDescription: String? {
        switch self {
        case .productNotFound(let id):
            return "StoreKit product '\(id)' not found."
        case .purchasePending:
            return "Purchase is pending approval."
        case .userCancelled:
            return "Purchase was cancelled."
        case .verificationFailed:
            return "Transaction signature verification failed."
        }
    }
}

/// UI-only feature gate enforcing `03-storage-reports-and-catalog-spec.md` §6.2.
/// Never gates calculation accuracy, safety checks, blockers, warnings, `.fast` assumptions, or sources.
public enum FeatureGate {
    public static let maxFreeProjects: Int = 3

    public static func canCreateProject(existingCount: Int, tier: AccessTier) -> Bool {
        switch tier {
        case .pro:
            return true
        case .free:
            return existingCount < maxFreeProjects
        }
    }

    public static func canExportBrandedFinalPDF(tier: AccessTier) -> Bool {
        tier == .pro
    }

    public static func canExportExtendedFormats(tier: AccessTier) -> Bool {
        tier == .pro
    }
}

/// StoreKit 2 implementation reading `Transaction.currentEntitlements` and observing `Transaction.updates`.
/// Offline-safe: StoreKit 2 caches signed transactions locally; if unavailable, falls back to `.free`
/// without blocking read/draft access to existing user projects.
public actor StoreKitEntitlementManager: EntitlementProvider {
    private var cachedTier: AccessTier = .free
    private var continuations: [UUID: AsyncStream<AccessTier>.Continuation] = [:]
    private var updatesTask: Task<Void, Never>?

    public init() {
        Task { [weak self] in
            await self?.startObservingTransactions()
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    public nonisolated var tierUpdates: AsyncStream<AccessTier> {
        AsyncStream { continuation in
            let id = UUID()
            Task { [weak self] in
                await self?.registerContinuation(id: id, continuation: continuation)
            }
            continuation.onTermination = { [weak self] _ in
                Task { [weak self] in
                    await self?.removeContinuation(id: id)
                }
            }
        }
    }

    public func currentTier() async -> AccessTier {
        await refreshEntitlements()
        return cachedTier
    }

    public func availableProducts() async throws -> [ProProductInfo] {
        let products = try await Product.products(for: ProProductID.allIDs)
        return products.map { product in
            ProProductInfo(
                id: product.id,
                displayName: product.displayName,
                description: product.description,
                displayPrice: product.displayPrice
            )
        }
    }

    public func purchase(productId: String) async throws -> AccessTier {
        let products = try await Product.products(for: [productId])
        guard let product = products.first else {
            throw EntitlementError.productNotFound(productId)
        }

        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            await transaction.finish()
            return await refreshEntitlements()
        case .pending:
            throw EntitlementError.purchasePending
        case .userCancelled:
            throw EntitlementError.userCancelled
        @unknown default:
            return cachedTier
        }
    }

    public func restorePurchases() async throws -> AccessTier {
        try await AppStore.sync()
        return await refreshEntitlements()
    }

    // MARK: - Private

    private func startObservingTransactions() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { break }
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    _ = await self.refreshEntitlements()
                }
            }
        }
    }

    @discardableResult
    private func refreshEntitlements() async -> AccessTier {
        var hasPro = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                if ProProductID.allIDs.contains(transaction.productID) && transaction.revocationDate == nil {
                    hasPro = true
                }
            }
        }
        let nextTier: AccessTier = hasPro ? .pro : .free
        if nextTier != cachedTier {
            cachedTier = nextTier
            for continuation in continuations.values {
                continuation.yield(nextTier)
            }
        }
        return cachedTier
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw EntitlementError.verificationFailed
        case .verified(let safe):
            return safe
        }
    }

    private func registerContinuation(id: UUID, continuation: AsyncStream<AccessTier>.Continuation) {
        continuations[id] = continuation
        continuation.yield(cachedTier)
    }

    private func removeContinuation(id: UUID) {
        continuations.removeValue(forKey: id)
    }
}

/// Deterministic stub for SwiftUI Previews and offline UI testing.
public actor StubEntitlementProvider: EntitlementProvider {
    private var tier: AccessTier

    public init(initialTier: AccessTier = .free) {
        self.tier = initialTier
    }

    public nonisolated var tierUpdates: AsyncStream<AccessTier> {
        AsyncStream { continuation in
            Task { [weak self] in
                guard let self else {
                    continuation.finish()
                    return
                }
                continuation.yield(await self.currentTier())
            }
        }
    }

    public func currentTier() async -> AccessTier {
        tier
    }

    public func availableProducts() async throws -> [ProProductInfo] {
        [
            ProProductInfo(
                id: ProProductID.monthly.rawValue,
                displayName: "Refrigeration Toolbox Pro (Monthly)",
                description: "Unlimited projects, M10 BOM & branded PDF reports",
                displayPrice: "$9.99"
            ),
            ProProductInfo(
                id: ProProductID.yearly.rawValue,
                displayName: "Refrigeration Toolbox Pro (Yearly)",
                description: "Full annual access to unlimited projects & reports",
                displayPrice: "$79.99"
            )
        ]
    }

    public func purchase(productId: String) async throws -> AccessTier {
        tier = .pro
        return tier
    }

    public func restorePurchases() async throws -> AccessTier {
        tier
    }
}
