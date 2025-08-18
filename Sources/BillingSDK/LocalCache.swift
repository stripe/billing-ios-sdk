import Foundation

public struct CacheEnvelope<T: Codable>: Codable {
  public let savedAt: Date
  public let value: T
}

public enum LocalCacheKeys {
  public static let suiteName = "com.stripe.billing-sdk"
  public static let entitlements = "com.stripe.billing-sdk.cache.entitlements"
  public static let buyButtons = "com.stripe.billing-sdk.cache.buy-buttons"
}

internal struct CacheNamespacer {
  let publishableKey: String
  let customerId: String?

  init(publishableKey: String, customerId: String?) {
    self.publishableKey = publishableKey
    self.customerId = customerId
  }

  func scopedKey(base: String) -> String {
    if let customerId = customerId {
      return "\(base).\(publishableKey).\(customerId)"
    }
    return "\(base).\(publishableKey)"
  }
}

public protocol KeyValueCache {
  func saveCodable<T: Codable>(_ value: T, forKey key: String, now: Date)
  func loadCodable<T: Codable>(forKey key: String, as type: T.Type) -> CacheEnvelope<T>?
  func clear(forKey key: String)
}

public final class UserDefaultsCache: KeyValueCache {
  private let defaults: UserDefaults

  public init(suiteName: String = LocalCacheKeys.suiteName) {
    if let defaults = UserDefaults(suiteName: suiteName) {
      self.defaults = defaults
    } else {
      self.defaults = .standard
    }
  }

  public func saveCodable<T: Codable>(_ value: T, forKey key: String, now: Date = Date()) {
    let envelope = CacheEnvelope(savedAt: now, value: value)
    do {
      let data = try JSONEncoder().encode(envelope)
      defaults.set(data, forKey: key)
    } catch {
      // Best-effort cache; ignore failures
    }
  }

  public func loadCodable<T: Codable>(forKey key: String, as type: T.Type) -> CacheEnvelope<T>? {
    guard let data = defaults.data(forKey: key) else { return nil }
    do {
      return try JSONDecoder().decode(CacheEnvelope<T>.self, from: data)
    } catch {
      return nil
    }
  }

  public func clear(forKey key: String) {
    defaults.removeObject(forKey: key)
  }
}

public final class InMemoryCache: KeyValueCache {
  private var storage: [String: Data] = [:]
  private let encoder = JSONEncoder()
  private let decoder = JSONDecoder()

  public init() {}

  public func saveCodable<T: Codable>(_ value: T, forKey key: String, now: Date = Date()) {
    let envelope = CacheEnvelope(savedAt: now, value: value)
    if let data = try? encoder.encode(envelope) {
      storage[key] = data
    }
  }

  public func loadCodable<T: Codable>(forKey key: String, as type: T.Type) -> CacheEnvelope<T>? {
    guard let data = storage[key] else { return nil }
    return try? decoder.decode(CacheEnvelope<T>.self, from: data)
  }

  public func clear(forKey key: String) {
    storage.removeValue(forKey: key)
  }
}
