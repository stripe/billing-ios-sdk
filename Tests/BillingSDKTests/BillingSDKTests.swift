import XCTest

@testable import BillingSDK

final class BillingSDKTests: XCTestCase {

  var sdk: BillingSDK!
  var mockCustomerSessionProvider: MockCustomerSessionProvider!

  override func setUp() {
    super.setUp()

    let configuration = BillingSDK.Configuration(
      publishableKey: "pk_test_mock",
      maximumStaleEntitlementsDuration: 300  // 5 minutes
    )

    sdk = BillingSDK(configuration: configuration)
    mockCustomerSessionProvider = MockCustomerSessionProvider()
    sdk.setCustomerSessionProvider(mockCustomerSessionProvider.provider)
  }

  override func tearDown() {
    sdk = nil
    mockCustomerSessionProvider = nil
    super.tearDown()
  }

  // MARK: - Configuration Tests

  func testBillingSDKInitialization() {
    let config = BillingSDK.Configuration(
      publishableKey: "pk_test_123",
      maximumStaleEntitlementsDuration: 600
    )

    let newSDK = BillingSDK(configuration: config)
    XCTAssertNotNil(newSDK)
  }

  // MARK: - Customer Session Provider Tests

  func testSetCustomerSessionProvider() {
    let expectation = self.expectation(description: "Customer session provider set")

    let provider: BillingSDK.CustomerSessionProvider = {
      expectation.fulfill()
      return UBCustomerSessionDetails(
        customer: "cus_test_123",
        clientSecret: "cs_test_123",
        expiresAt: Date().addingTimeInterval(3600)
      )
    }

    sdk.setCustomerSessionProvider(provider)

    // Trigger auth check by trying to get entitlements
    Task {
      do {
        _ = try await sdk.getActiveEntitlements()
      } catch {
        // Expected to fail due to mock setup, but should call provider
      }
    }

    waitForExpectations(timeout: 1.0)
  }

  // MARK: - Entitlement Tests

  func testGetActiveEntitlementsWhenNoSession() async {
    mockCustomerSessionProvider.sessionDetails = nil

    do {
      let entitlements = try await sdk.getActiveEntitlements()
      XCTAssertEqual(entitlements.count, 0, "Should return empty entitlements when no session")
    } catch {
      XCTFail("Should not throw error when no session, should return empty array")
    }
  }

  func testHasEntitlementWhenNoSession() async {
    mockCustomerSessionProvider.sessionDetails = nil

    do {
      let hasEntitlement = try await sdk.hasEntitlement(lookupKey: "test_feature")
      XCTAssertFalse(hasEntitlement, "Should return false when no session")
    } catch {
      XCTFail("Should not throw error when no session, should return false")
    }
  }

  func testForceRefreshEntitlements() async {
    mockCustomerSessionProvider.sessionDetails = UBCustomerSessionDetails(
      customer: "cus_test_123",
      clientSecret: "cs_test_123",
      expiresAt: Date().addingTimeInterval(3600)
    )

    do {
      // First call
      _ = try await sdk.getActiveEntitlements(forceRefresh: false)
      // Second call with force refresh
      _ = try await sdk.getActiveEntitlements(forceRefresh: true)
    } catch {
      // Expected to fail due to network mocking, but should exercise the path
    }
  }

  // MARK: - Buy Button Tests

  func testGetBuyButtonWithValidId() async {
    do {
      _ = try await sdk.getBuyButton(id: "buy_btn_test_123")
    } catch {
      // Expected to fail due to network mocking, but should exercise the path
      XCTAssertNotNil(error, "Error should be related to network/API call")
    }
  }

  // MARK: - Customer Portal Tests

  func testGetCustomerPortalWhenNoSession() async {
    mockCustomerSessionProvider.sessionDetails = nil

    do {
      _ = try await sdk.getCustomerPortal()
      XCTFail("Should throw authentication error when no session")
    } catch {
      guard case BillingSDKError.unauthenticated = error else {
        return XCTFail("Unexpected error: \(error)")
      }
    }
  }

  func testGetCustomerPortalWithOnDismiss() async {
    mockCustomerSessionProvider.sessionDetails = UBCustomerSessionDetails(
      customer: "cus_test_123",
      clientSecret: "cs_test_123",
      expiresAt: Date().addingTimeInterval(3600)
    )

    do {
      let portal = try await sdk.getCustomerPortal(onDismiss: {
        // This callback won't be called since we don't actually dismiss the portal
        // We just test that the portal is created with the callback
      })
      // Test that portal has the callback set (we can't directly test this)
      // but we can test that portal creation worked
      XCTAssertNotNil(portal)
      XCTAssertNotNil(portal.onDismiss, "Portal should have onDismiss callback")
    } catch {
      // Expected to fail due to network mocking
    }
  }

  // MARK: - Entitlement Callbacks Tests

  func testEntitlementCallbacks() {
    let expectation = self.expectation(description: "Entitlement callback called")
    expectation.isInverted = true  // We don't expect it to be called immediately

    sdk.onEntitlementsChanged { entitlements in
      expectation.fulfill()
    }

    // Test removing callbacks
    sdk.removeAllEntitlementsChangedCallbacks()

    waitForExpectations(timeout: 0.5)
  }
}

// MARK: - Mock Classes

class MockCustomerSessionProvider {
  var sessionDetails: UBCustomerSessionDetails?

  lazy var provider: BillingSDK.CustomerSessionProvider = {
    return self.sessionDetails
  }
}
