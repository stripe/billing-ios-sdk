import XCTest

@testable import BillingSDK

final class AuthManagerTests: XCTestCase {

  var authManager: AuthManager!
  var mockRefreshAuth: MockRefreshAuth!
  var mockMintEphemeralKey: MockMintEphemeralKey!

  override func setUp() {
    super.setUp()

    mockRefreshAuth = MockRefreshAuth()
    mockMintEphemeralKey = MockMintEphemeralKey()

    authManager = AuthManager(
      refreshAuth: mockRefreshAuth.refreshAuth,
      mintEphemeralKey: mockMintEphemeralKey.mintEphemeralKey
    )
  }

  override func tearDown() {
    authManager = nil
    mockRefreshAuth = nil
    mockMintEphemeralKey = nil
    super.tearDown()
  }

  // MARK: - Login State Tests

  func testHasSessionPresentWhenNoSession() async throws {
    mockRefreshAuth.customerSession = nil

    let hasSession = try await authManager.hasSessionPresent()
    XCTAssertFalse(hasSession, "Should return false when no customer session")
  }

  func testHasSessionPresentWhenSessionExists() async throws {
    mockRefreshAuth.customerSession = CustomerSession(
      secret: "cs_test_123",
      expiresAt: Date().addingTimeInterval(3600),
      customer: "cus_test_123"
    )

    let hasSession = try await authManager.hasSessionPresent()
    XCTAssertTrue(hasSession, "Should return true when customer session exists")
  }

  // MARK: - Customer ID Tests

  func testGetCustomerIdWhenNoSession() async {
    mockRefreshAuth.customerSession = nil

    do {
      _ = try await authManager.getCustomerId()
      XCTFail("Should throw authentication error when no session")
    } catch {
      guard case BillingSDKError.unauthenticated = error else {
        return XCTFail("Unexpected error type: \(error)")
      }
    }
  }

  func testGetCustomerIdWhenSessionExists() async throws {
    mockRefreshAuth.customerSession = CustomerSession(
      secret: "cs_test_123",
      expiresAt: Date().addingTimeInterval(3600),
      customer: "cus_test_123"
    )

    let customerId = try await authManager.getCustomerId()
    XCTAssertEqual(customerId, "cus_test_123")
  }

  // MARK: - Ephemeral Key Tests

  func testGetEphemeralKeyWhenNoSession() async {
    mockRefreshAuth.customerSession = nil

    do {
      _ = try await authManager.getEphemeralKey(purpose: .buyButton)
      XCTFail("Should throw authentication error when no session")
    } catch {
      guard case BillingSDKError.unauthenticated = error else {
        return XCTFail("Unexpected error type: \(error)")
      }
    }
  }

  func testGetEphemeralKeyForBuyButton() async throws {
    mockRefreshAuth.customerSession = CustomerSession(
      secret: "cs_test_123",
      expiresAt: Date().addingTimeInterval(3600),
      customer: "cus_test_123"
    )

    mockMintEphemeralKey.ephemeralKey = ApiKey(
      key: "ek_test_buybutton",
      expiresAt: Date().addingTimeInterval(900)  // 15 minutes
    )
    mockMintEphemeralKey.enabledPurposes = [.buyButton, .customerPortal, .entitlements]

    let key = try await authManager.getEphemeralKey(purpose: .buyButton)
    XCTAssertEqual(key, "ek_test_buybutton")
    XCTAssertEqual(mockMintEphemeralKey.lastPurpose, .buyButton)
    XCTAssertEqual(mockMintEphemeralKey.lastApiKey, "cs_test_123")
  }

  func testGetEphemeralKeyForCustomerPortal() async throws {
    mockRefreshAuth.customerSession = CustomerSession(
      secret: "cs_test_123",
      expiresAt: Date().addingTimeInterval(3600),
      customer: "cus_test_123"
    )

    mockMintEphemeralKey.ephemeralKey = ApiKey(
      key: "ek_test_portal",
      expiresAt: Date().addingTimeInterval(900)
    )
    mockMintEphemeralKey.enabledPurposes = [.customerPortal]

    let key = try await authManager.getEphemeralKey(purpose: .customerPortal)
    XCTAssertEqual(key, "ek_test_portal")
    XCTAssertEqual(mockMintEphemeralKey.lastPurpose, .customerPortal)
  }

  func testGetEphemeralKeyForEntitlements() async throws {
    mockRefreshAuth.customerSession = CustomerSession(
      secret: "cs_test_123",
      expiresAt: Date().addingTimeInterval(3600),
      customer: "cus_test_123"
    )

    mockMintEphemeralKey.ephemeralKey = ApiKey(
      key: "ek_test_entitlements",
      expiresAt: Date().addingTimeInterval(900)
    )
    mockMintEphemeralKey.enabledPurposes = [.entitlements]

    let key = try await authManager.getEphemeralKey(purpose: .entitlements)
    XCTAssertEqual(key, "ek_test_entitlements")
    XCTAssertEqual(mockMintEphemeralKey.lastPurpose, .entitlements)
  }

  // MARK: - Key Caching Tests

  func testEphemeralKeyCaching() async throws {
    mockRefreshAuth.customerSession = CustomerSession(
      secret: "cs_test_123",
      expiresAt: Date().addingTimeInterval(3600),
      customer: "cus_test_123"
    )

    mockMintEphemeralKey.ephemeralKey = ApiKey(
      key: "ek_test_cached",
      expiresAt: Date().addingTimeInterval(900)
    )
    mockMintEphemeralKey.enabledPurposes = [.buyButton]

    // First call - should mint new key
    let key1 = try await authManager.getEphemeralKey(purpose: .buyButton)
    XCTAssertEqual(mockMintEphemeralKey.callCount, 1)

    // Second call - should use cached key
    let key2 = try await authManager.getEphemeralKey(purpose: .buyButton)
    XCTAssertEqual(key1, key2)
    XCTAssertEqual(
      mockMintEphemeralKey.callCount, 1, "Should not mint new key when cached key is valid")
  }

  func testExpiredKeyCaching() async throws {
    mockRefreshAuth.customerSession = CustomerSession(
      secret: "cs_test_123",
      expiresAt: Date().addingTimeInterval(3600),
      customer: "cus_test_123"
    )

    // Set expired key
    mockMintEphemeralKey.ephemeralKey = ApiKey(
      key: "ek_test_expired",
      expiresAt: Date().addingTimeInterval(-100)  // Already expired
    )
    mockMintEphemeralKey.enabledPurposes = [.buyButton]

    let key1 = try await authManager.getEphemeralKey(purpose: .buyButton)
    XCTAssertEqual(mockMintEphemeralKey.callCount, 1)

    // Set new key for second call
    mockMintEphemeralKey.ephemeralKey = ApiKey(
      key: "ek_test_new",
      expiresAt: Date().addingTimeInterval(900)
    )
    mockMintEphemeralKey.enabledPurposes = [.buyButton]

    let key2 = try await authManager.getEphemeralKey(purpose: .buyButton)
    XCTAssertEqual(
      mockMintEphemeralKey.callCount, 2, "Should mint new key when cached key is expired")
    XCTAssertNotEqual(key1, key2)
  }

  // MARK: - Session Refresh Tests

  func testSessionRefresh() async throws {
    // Initially no session
    mockRefreshAuth.customerSession = nil
    var hasSession = try await authManager.hasSessionPresent()
    XCTAssertFalse(hasSession)

    // Set session and check again
    mockRefreshAuth.customerSession = CustomerSession(
      secret: "cs_test_refreshed",
      expiresAt: Date().addingTimeInterval(3600),
      customer: "cus_refreshed"
    )

    hasSession = try await authManager.hasSessionPresent()
    XCTAssertTrue(hasSession)

    let customerId = try await authManager.getCustomerId()
    XCTAssertEqual(customerId, "cus_refreshed")
  }

  // MARK: - SetRefreshAuth Tests

  func testSetRefreshAuth() async throws {
    let newRefreshAuth = MockRefreshAuth()
    newRefreshAuth.customerSession = CustomerSession(
      secret: "cs_test_new",
      expiresAt: Date().addingTimeInterval(3600),
      customer: "cus_new"
    )

    await authManager.setRefreshAuth(newRefreshAuth.refreshAuth)

    let customerId = try await authManager.getCustomerId()
    XCTAssertEqual(customerId, "cus_new")
  }
}

// MARK: - Key Purpose Tests

final class KeyPurposeTests: XCTestCase {

  func testKeyPurposeStripePurpose() {
    XCTAssertEqual(KeyPurpose.buyButton.asStripePurpose(), "buybutton")
    XCTAssertEqual(KeyPurpose.customerPortal.asStripePurpose(), "customer_portal")
    XCTAssertEqual(KeyPurpose.entitlements.asStripePurpose(), "active_entitlements")
  }
}

// MARK: - ApiKey Tests

final class ApiKeyTests: XCTestCase {

  func testApiKeyInitialization() {
    let expiresAt = Date().addingTimeInterval(3600)
    let apiKey = ApiKey(key: "test_key", expiresAt: expiresAt)

    XCTAssertEqual(apiKey.key, "test_key")
    XCTAssertEqual(apiKey.expiresAt, expiresAt)
  }
}

// MARK: - CustomerSession Tests

final class CustomerSessionTests: XCTestCase {

  func testCustomerSessionInitialization() {
    let expiresAt = Date().addingTimeInterval(3600)
    let session = CustomerSession(
      secret: "cs_test_123",
      expiresAt: expiresAt,
      customer: "cus_test_123"
    )

    XCTAssertEqual(session.secret, "cs_test_123")
    XCTAssertEqual(session.expiresAt, expiresAt)
    XCTAssertEqual(session.customer, "cus_test_123")
  }
}

// MARK: - Mock Classes

class MockRefreshAuth {
  var customerSession: CustomerSession?
  var callCount = 0

  lazy var refreshAuth: AuthManager.RefreshAuth = { [weak self] in
    guard let self = self else { return nil }
    self.callCount += 1
    return self.customerSession
  }
}

class MockMintEphemeralKey {
  var ephemeralKey: ApiKey?
  var lastPurpose: KeyPurpose?
  var lastApiKey: String?
  var callCount = 0
  var shouldThrow = false
  var enabledPurposes: Set<KeyPurpose> = []

  lazy var mintEphemeralKey: AuthManager.MintEphemeralKey = { [weak self] purpose, apiKey in
    guard let self = self else { throw NSError(domain: "MockError", code: -1) }

    self.callCount += 1
    self.lastPurpose = purpose
    self.lastApiKey = apiKey

    if self.shouldThrow {
      throw NSError(
        domain: "MockError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock error"])
    }

    guard let key = self.ephemeralKey else {
      throw NSError(
        domain: "MockError", code: -1, userInfo: [NSLocalizedDescriptionKey: "No mock key set"])
    }

    return (key, self.enabledPurposes)
  }
}
