import Foundation

public struct ApiKey {
  let key: String
  let expiresAt: Date

  public init(key: String, expiresAt: Date) {
    self.key = key
    self.expiresAt = expiresAt
  }
}

public enum KeyPurpose: Hashable {
  case buyButton
  case customerPortal
  case entitlements

  internal func asStripePurpose() -> String {
    switch self {
    case .buyButton:
      return "buybutton"
    case .customerPortal:
      return "customer_portal"
    case .entitlements:
      return "active_entitlements"
    }
  }
}

public struct CustomerSession {
  public let secret: String
  public let expiresAt: Date
  public let customer: String

  public init(secret: String, expiresAt: Date, customer: String) {
    self.secret = secret
    self.expiresAt = expiresAt
    self.customer = customer
  }
}

private struct SessionState {
  let session: CustomerSession
  var claimedPurposes: Set<KeyPurpose>
  var enabledPurposes: Set<KeyPurpose>

  init(session: CustomerSession) {
    self.session = session
    self.claimedPurposes = Set<KeyPurpose>()
    self.enabledPurposes = Set<KeyPurpose>()
  }

  var isFullyClaimed: Bool {
    // Fully claimed if all enabled purposes for this session are claimed
    if enabledPurposes.isEmpty { return false }
    return enabledPurposes.isSubset(of: claimedPurposes)
  }

  var isValid: Bool {
    return session.expiresAt > Date() && !isFullyClaimed
  }
}

private struct EphemeralKeys {
  var buyButton: ApiKey?
  var customerPortal: ApiKey?
  var entitlements: ApiKey?

  public init(buyButton: ApiKey?, customerPortal: ApiKey?, entitlements: ApiKey?) {
    self.buyButton = buyButton
    self.customerPortal = customerPortal
    self.entitlements = entitlements
  }
}

public actor AuthManager {
  private var sessionState: SessionState?
  private var ephemeralKeys: EphemeralKeys
  private let mintEphemeralKey: MintEphemeralKey
  private var refreshAuth: RefreshAuth

  public typealias RefreshAuth = () async throws -> CustomerSession?
  public typealias MintEphemeralKey = (_: KeyPurpose, _: String) async throws -> (
    ApiKey, Set<KeyPurpose>
  )

  public init(refreshAuth: @escaping RefreshAuth, mintEphemeralKey: @escaping MintEphemeralKey) {
    self.mintEphemeralKey = mintEphemeralKey
    self.refreshAuth = refreshAuth
    self.sessionState = nil
    self.ephemeralKeys = EphemeralKeys(buyButton: nil, customerPortal: nil, entitlements: nil)
  }

  public func reset() {
    self.sessionState = nil
    self.ephemeralKeys = EphemeralKeys(buyButton: nil, customerPortal: nil, entitlements: nil)
  }

  public func setRefreshAuth(_ refreshAuth: @escaping RefreshAuth) {
    self.refreshAuth = refreshAuth
  }

  private func getCustomerSession() async throws -> CustomerSession? {
    if let sessionState = sessionState, sessionState.isValid {
      return sessionState.session
    }

    let customerSession = try await refreshAuth()
    if let session = customerSession {
      self.sessionState = SessionState(session: session)
    } else {
      self.sessionState = nil
    }
    return customerSession
  }

  public func hasSessionPresent() async throws -> Bool {
    if (try await getCustomerSession()) != nil {
      return true
    }
    return false
  }

  public func getCustomerId() async throws -> String {
    guard let customerSession = try await getCustomerSession() else {
      throw BillingSDKError.unauthenticated
    }
    return customerSession.customer
  }

  public func getEphemeralKey(purpose: KeyPurpose) async throws -> String {
    guard let customerSession = try await getCustomerSession() else {
      throw BillingSDKError.unauthenticated
    }

    var cachedKey: ApiKey?
    switch purpose {
    case .buyButton:
      cachedKey = self.ephemeralKeys.buyButton
    case .customerPortal:
      cachedKey = self.ephemeralKeys.customerPortal
    case .entitlements:
      cachedKey = self.ephemeralKeys.entitlements
    }

    if let cached = cachedKey, cached.expiresAt > Date() {
      return cached.key
    }

    // Attempt to mint the ephemeral key, and if the session is expired, refresh and retry once.
    let mintedKey: ApiKey
    let enabledFromClaim: Set<KeyPurpose>
    do {
      let (ephemeralKey, enabledPurposes) = try await mintEphemeralKey(
        purpose, customerSession.secret)
      mintedKey = ephemeralKey
      enabledFromClaim = enabledPurposes
    } catch let error as StripeAPIError {
      if let code = error.stripeError?.code, code == "customer_session_expired" {
        // Try to refresh the session and retry once
        if let refreshedSession = try await refreshAuth() {
          // Replace session state and clear any cached keys since they belong to the old session
          self.sessionState = SessionState(session: refreshedSession)
          self.ephemeralKeys = EphemeralKeys(buyButton: nil, customerPortal: nil, entitlements: nil)

          let (ephemeralKey, enabledPurposes) = try await mintEphemeralKey(
            purpose, refreshedSession.secret)
          mintedKey = ephemeralKey
          enabledFromClaim = enabledPurposes
        } else {
          throw BillingSDKError.unauthenticated
        }
      } else {
        throw BillingSDKError.fromStripeAPIError(error)
      }
    } catch {
      throw BillingSDKError.network(underlying: error)
    }

    // Mark this purpose as claimed for the current session
    if var sessionState = self.sessionState {
      if !enabledFromClaim.isEmpty {
        sessionState.enabledPurposes = enabledFromClaim
      }
      sessionState.claimedPurposes.insert(purpose)
      self.sessionState = sessionState
    }

    switch purpose {
    case .buyButton:
      self.ephemeralKeys.buyButton = mintedKey
    case .customerPortal:
      self.ephemeralKeys.customerPortal = mintedKey
    case .entitlements:
      self.ephemeralKeys.entitlements = mintedKey
    }
    return mintedKey.key
  }
}
