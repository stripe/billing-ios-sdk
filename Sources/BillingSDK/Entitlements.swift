import Foundation
import OSLog

/// A customer's access to a specific feature.
public struct Entitlement: Codable, Identifiable {
  public let id: String
  public let feature: String
  public let lookupKey: String

  public init(id: String, feature: String, lookupKey: String) {
    self.id = id
    self.feature = feature
    self.lookupKey = lookupKey
  }
}

public struct EntitlementManagerConfiguration {
  public let maximumStaleDuration: TimeInterval

  public init(maximumStaleDuration: TimeInterval) {
    self.maximumStaleDuration = maximumStaleDuration
  }
}

public final class EntitlementManager {
  private let configuration: EntitlementManagerConfiguration
  private let refreshEntitlements: RefreshEntitlements
  private var lastUpdated: Date?
  private var entitlements: [Entitlement]
  private var entitlementsChangedCallbacks: [(([Entitlement]) -> Void)] = []
  private let cache: KeyValueCache

  public typealias RefreshEntitlements = () async throws -> [Entitlement]
  public typealias EntitlementsChangedCallback = ([Entitlement]) -> Void

  public convenience init(
    configuration: EntitlementManagerConfiguration,
    refreshEntitlements: @escaping RefreshEntitlements
  ) {
    self.init(
      configuration: configuration,
      refreshEntitlements: refreshEntitlements,
      cache: UserDefaultsCache()
    )
  }

  public init(
    configuration: EntitlementManagerConfiguration,
    refreshEntitlements: @escaping RefreshEntitlements,
    cache: KeyValueCache
  ) {
    self.configuration = configuration
    self.cache = cache

    if let cached: CacheEnvelope<[Entitlement]> =
      cache.loadCodable(forKey: LocalCacheKeys.entitlements, as: [Entitlement].self)
    {
      self.entitlements = cached.value
      self.lastUpdated = nil
    } else {
      self.lastUpdated = nil
      self.entitlements = []
    }

    self.refreshEntitlements = refreshEntitlements
  }

  public func clearCaches() {
    cache.clear(forKey: LocalCacheKeys.entitlements)
    lastUpdated = nil
  }

  public func getActiveEntitlements(forceRefresh: Bool = false) async throws -> [Entitlement] {
    let previousEntitlements = self.entitlements

    let reason = determineRefreshReason(forceRefresh: forceRefresh)
    switch reason {
    case .none:
      break
    case .force:
      Logger.lifecycle.info("Refreshing entitlements since forceRefresh is true")
      try await performRefresh()
    case .firstCall:
      Logger.lifecycle.info("Refreshing entitlements since this is the first call")
      try await performRefresh()
      // On first population, always notify so hosts can initialize UI with real state
      notifyEntitlementsChanged(self.entitlements)
    case .stale:
      Logger.lifecycle.info("Refreshing entitlements since lastUpdated is stale")
      try await performRefresh()
    }

    if reason != .firstCall,
      entitlementsDidChange(from: previousEntitlements, to: self.entitlements)
    {
      notifyEntitlementsChanged(self.entitlements)
    }

    return self.entitlements
  }

  public func isEntitlementActive(lookupKey: String, forceRefresh: Bool = false) async throws
    -> Bool
  {
    let entitlements = try await getActiveEntitlements(forceRefresh: forceRefresh)
    return entitlements.contains { entitlement in
      entitlement.lookupKey == lookupKey
    }
  }

  public func addEntitlementsChangedCallback(_ callback: @escaping EntitlementsChangedCallback) {
    entitlementsChangedCallbacks.append(callback)
  }

  public func removeAllEntitlementsChangedCallbacks() {
    entitlementsChangedCallbacks.removeAll()
  }

  private func notifyEntitlementsChanged(_ newEntitlements: [Entitlement]) {
    for callback in entitlementsChangedCallbacks {
      callback(newEntitlements)
    }
  }

  private func entitlementsDidChange(from previous: [Entitlement], to current: [Entitlement])
    -> Bool
  {
    guard previous.count == current.count else { return true }
    let previousIds = Set(previous.map { $0.id })
    let currentIds = Set(current.map { $0.id })
    return previousIds != currentIds
  }

  private enum RefreshReason { case none, force, firstCall, stale }

  private func determineRefreshReason(forceRefresh: Bool) -> RefreshReason {
    if forceRefresh { return .force }
    if lastUpdated == nil { return .firstCall }
    if let last = lastUpdated,
      Date().timeIntervalSince(last) > configuration.maximumStaleDuration
    {
      return .stale
    }
    return .none
  }

  private func performRefresh() async throws {
    let previous = self.entitlements

    do {
      let fresh = try await refreshEntitlements()
      self.entitlements = fresh
      self.lastUpdated = Date()
      cache.saveCodable(
        self.entitlements, forKey: LocalCacheKeys.entitlements, now: self.lastUpdated!)
    } catch {
      if !isNetworkError(error) { throw error }
      if !previous.isEmpty {
        Logger.lifecycle.info("Using in-memory entitlements due to refresh failure")
        self.entitlements = previous
        return
      }
      if let cached: CacheEnvelope<[Entitlement]> =
        cache.loadCodable(forKey: LocalCacheKeys.entitlements, as: [Entitlement].self)
      {
        self.entitlements = cached.value
        self.lastUpdated = cached.savedAt
        Logger.lifecycle.info("Using cached entitlements due to refresh failure")
        return
      }
      throw error
    }
  }

  private func isNetworkError(_ error: Error) -> Bool {
    if let stripeError = error as? StripeAPIError {
      return stripeError.errorType == .networkError
    }
    if (error as? URLError) != nil { return true }
    let ns = error as NSError
    return ns.domain == NSURLErrorDomain
  }
}
