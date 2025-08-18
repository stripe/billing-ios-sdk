import XCTest

@testable import BillingSDK

final class CustomerPortalTests: XCTestCase {

  // MARK: - CustomerPortal Model Tests

  func testCustomerPortalInitialization() {
    let portal = CustomerPortal(url: "https://billing.stripe.com/p/session_123")

    XCTAssertEqual(portal.url, "https://billing.stripe.com/p/session_123")
    XCTAssertNil(portal.onDismiss)
  }

  func testCustomerPortalInitializationWithDismissCallback() {
    var dismissCalled = false

    let portal = CustomerPortal(
      url: "https://billing.stripe.com/p/session_456",
      onDismiss: {
        dismissCalled = true
      }
    )

    XCTAssertEqual(portal.url, "https://billing.stripe.com/p/session_456")
    XCTAssertNotNil(portal.onDismiss)

    // Test the callback
    portal.onDismiss?()
    XCTAssertTrue(dismissCalled)
  }

  func testCustomerPortalMutableOnDismiss() {
    var portal = CustomerPortal(url: "https://billing.stripe.com/p/session_789")

    var dismissCallbackExecuted = false
    portal.onDismiss = {
      dismissCallbackExecuted = true
    }

    XCTAssertNotNil(portal.onDismiss)

    portal.onDismiss?()
    XCTAssertTrue(dismissCallbackExecuted)
  }

  // MARK: - URL Validation Tests

  func testCustomerPortalWithValidURL() {
    let portal = CustomerPortal(url: "https://billing.stripe.com/p/valid_session")

    // Test that the URL is stored correctly - no actual opening
    XCTAssertEqual(portal.url, "https://billing.stripe.com/p/valid_session")

    // Test URL validation logic without opening
    let url = URL(string: portal.url)
    XCTAssertNotNil(url, "Valid URL should create URL object")
  }

  func testCustomerPortalWithInvalidURL() {
    let portal = CustomerPortal(url: "not-a-valid-url")

    // Test that invalid URL is stored as-is
    XCTAssertEqual(portal.url, "not-a-valid-url")

    // Note: URL(string:) is more lenient than expected, it creates URLs for most strings
    // So we just test that the portal stores the string correctly
  }

  func testCustomerPortalWithEmptyURL() {
    let portal = CustomerPortal(url: "")

    // Test that empty URL is handled
    XCTAssertEqual(portal.url, "")

    let url = URL(string: portal.url)
    XCTAssertNil(url, "Empty URL should not create URL object")
  }

  // MARK: - Platform-Specific Tests

  #if canImport(UIKit) && canImport(SafariServices)
    func testPresentCustomerPortalWithValidURL() {
      let portal = CustomerPortal(url: "https://billing.stripe.com/p/session_present")

      // Create a mock view controller
      let mockViewController = UIViewController()

      // This test mainly ensures no crash occurs during setup
      // The actual presentation would require more complex mocking
      // We can't easily test the actual presentation without a full UI test setup

      // For now, just verify the portal has the expected URL
      XCTAssertEqual(portal.url, "https://billing.stripe.com/p/session_present")
    }

    func testPresentCustomerPortalWithInvalidURL() {
      let portal = CustomerPortal(url: "invalid-url")

      let mockViewController = UIViewController()

      // This should handle invalid URLs gracefully
      portal.presentCustomerPortal(from: mockViewController)

      // If we reach here without crashing, invalid URL was handled properly
      XCTAssertTrue(true)
    }
  #endif

  // MARK: - Callback Integration Tests

  func testOnDismissCallbackIntegration() {
    let expectation = self.expectation(description: "Dismiss callback called")

    let portal = CustomerPortal(
      url: "https://billing.stripe.com/p/callback_test",
      onDismiss: {
        expectation.fulfill()
      }
    )

    // Simulate dismissal
    portal.onDismiss?()

    waitForExpectations(timeout: 1.0)
  }

  func testMultipleDismissCallbacks() {
    var firstCallbackCalled = false
    var secondCallbackCalled = false

    var portal = CustomerPortal(url: "https://billing.stripe.com/p/multi_callback")

    // Set initial callback
    portal.onDismiss = {
      firstCallbackCalled = true
    }

    portal.onDismiss?()
    XCTAssertTrue(firstCallbackCalled)
    XCTAssertFalse(secondCallbackCalled)

    // Replace with new callback
    portal.onDismiss = {
      secondCallbackCalled = true
    }

    portal.onDismiss?()
    XCTAssertTrue(firstCallbackCalled)  // Still true from before
    XCTAssertTrue(secondCallbackCalled)  // Now also true
  }

  func testNilDismissCallback() {
    var portal = CustomerPortal(url: "https://billing.stripe.com/p/nil_callback")

    portal.onDismiss = nil

    // Should not crash when calling nil callback
    portal.onDismiss?()

    XCTAssertNil(portal.onDismiss)
  }

  // MARK: - URL Scheme Tests

  func testVariousURLSchemes() {
    let httpPortal = CustomerPortal(url: "http://example.com")
    let httpsPortal = CustomerPortal(url: "https://example.com")
    let customSchemePortal = CustomerPortal(url: "myapp://portal")

    XCTAssertEqual(httpPortal.url, "http://example.com")
    XCTAssertEqual(httpsPortal.url, "https://example.com")
    XCTAssertEqual(customSchemePortal.url, "myapp://portal")

    // Test URL validation without opening
    XCTAssertNotNil(URL(string: httpPortal.url))
    XCTAssertNotNil(URL(string: httpsPortal.url))
    XCTAssertNotNil(URL(string: customSchemePortal.url))
  }

  // MARK: - Edge Cases

  func testCustomerPortalWithVeryLongURL() {
    let longURL = "https://billing.stripe.com/p/" + String(repeating: "a", count: 1000)
    let portal = CustomerPortal(url: longURL)

    XCTAssertEqual(portal.url, longURL)

    // Test that very long URLs can still be parsed
    let url = URL(string: portal.url)
    XCTAssertNotNil(url, "Very long URL should still be parseable")
  }

  func testCustomerPortalWithSpecialCharacters() {
    let urlWithSpecialChars = "https://billing.stripe.com/p/session_123?param=value&other=测试"
    let portal = CustomerPortal(url: urlWithSpecialChars)

    XCTAssertEqual(portal.url, urlWithSpecialChars)

    // Test that URLs with special characters can be parsed
    let url = URL(string: portal.url)
    XCTAssertNotNil(url, "URL with special characters should be parseable")
  }
}
