import XCTest

@testable import BillingSDK

final class EntitlementManagerTests: XCTestCase {

  var entitlementManager: EntitlementManager!
  var mockRefreshEntitlements: MockRefreshEntitlements!
  var configuration: EntitlementManagerConfiguration!

  override func setUp() {
    super.setUp()

    configuration = EntitlementManagerConfiguration(maximumStaleDuration: 300)  // 5 minutes
    mockRefreshEntitlements = MockRefreshEntitlements()

    entitlementManager = EntitlementManager(
      configuration: configuration,
      refreshEntitlements: mockRefreshEntitlements.refreshEntitlements
    )
  }

  override func tearDown() {
    entitlementManager = nil
    mockRefreshEntitlements = nil
    configuration = nil
    super.tearDown()
  }

  // MARK: - Configuration Tests

  func testEntitlementManagerConfiguration() {
    XCTAssertEqual(configuration.maximumStaleDuration, 300)

    let customConfig = EntitlementManagerConfiguration(maximumStaleDuration: 600)
    XCTAssertEqual(customConfig.maximumStaleDuration, 600)
  }

  // MARK: - Basic Entitlement Tests

  func testGetActiveEntitlementsFirstCall() async throws {
    let sampleEntitlements = [
      Entitlement(id: "ent_1", feature: "premium_feature", lookupKey: "premium"),
      Entitlement(id: "ent_2", feature: "pro_feature", lookupKey: "pro"),
    ]

    mockRefreshEntitlements.entitlements = sampleEntitlements

    let entitlements = try await entitlementManager.getActiveEntitlements()

    XCTAssertEqual(entitlements.count, 2)
    XCTAssertEqual(entitlements[0].id, "ent_1")
    XCTAssertEqual(entitlements[0].feature, "premium_feature")
    XCTAssertEqual(entitlements[0].lookupKey, "premium")
    XCTAssertEqual(mockRefreshEntitlements.callCount, 1)
  }

  func testGetActiveEntitlementsEmpty() async throws {
    mockRefreshEntitlements.entitlements = []

    let entitlements = try await entitlementManager.getActiveEntitlements()

    XCTAssertEqual(entitlements.count, 0)
    XCTAssertEqual(mockRefreshEntitlements.callCount, 1)
  }

  func testForceRefreshEntitlements() async throws {
    let initialEntitlements = [
      Entitlement(id: "ent_1", feature: "feature_1", lookupKey: "key_1")
    ]
    let updatedEntitlements = [
      Entitlement(id: "ent_1", feature: "feature_1", lookupKey: "key_1"),
      Entitlement(id: "ent_2", feature: "feature_2", lookupKey: "key_2"),
    ]

    mockRefreshEntitlements.entitlements = initialEntitlements

    // First call - should refresh on first call
    let firstResult = try await entitlementManager.getActiveEntitlements()
    XCTAssertEqual(firstResult.count, 1)
    XCTAssertEqual(mockRefreshEntitlements.callCount, 1)

    // Change mock data
    mockRefreshEntitlements.entitlements = updatedEntitlements

    // Second call without force refresh - should use cached
    let secondResult = try await entitlementManager.getActiveEntitlements(forceRefresh: false)
    XCTAssertEqual(secondResult.count, 1)  // Still cached
    XCTAssertEqual(mockRefreshEntitlements.callCount, 1)  // No additional call

    // Third call with force refresh - should fetch new data
    let thirdResult = try await entitlementManager.getActiveEntitlements(forceRefresh: true)
    XCTAssertEqual(thirdResult.count, 2)  // New data
    XCTAssertEqual(mockRefreshEntitlements.callCount, 2)  // Additional call made
  }

  // MARK: - Individual Entitlement Lookup Tests

  func testIsEntitlementActiveWithExistingKey() async throws {
    let entitlements = [
      Entitlement(id: "ent_1", feature: "premium", lookupKey: "premium_access"),
      Entitlement(id: "ent_2", feature: "pro", lookupKey: "pro_access"),
    ]

    mockRefreshEntitlements.entitlements = entitlements

    let hasPremium = try await entitlementManager.isEntitlementActive(lookupKey: "premium_access")
    let hasPro = try await entitlementManager.isEntitlementActive(lookupKey: "pro_access")

    XCTAssertTrue(hasPremium)
    XCTAssertTrue(hasPro)
  }

  func testIsEntitlementActiveWithNonExistingKey() async throws {
    let entitlements = [
      Entitlement(id: "ent_1", feature: "basic", lookupKey: "basic_access")
    ]

    mockRefreshEntitlements.entitlements = entitlements

    let hasNonExisting = try await entitlementManager.isEntitlementActive(
      lookupKey: "non_existing_key")

    XCTAssertFalse(hasNonExisting)
  }

  func testIsEntitlementActiveWithEmptyEntitlements() async throws {
    mockRefreshEntitlements.entitlements = []

    let hasAny = try await entitlementManager.isEntitlementActive(lookupKey: "any_key")

    XCTAssertFalse(hasAny)
  }

  func testIsEntitlementActiveWithForceRefresh() async throws {
    // Initially no entitlements
    mockRefreshEntitlements.entitlements = []

    let hasInitially = try await entitlementManager.isEntitlementActive(lookupKey: "premium")
    XCTAssertFalse(hasInitially)
    XCTAssertEqual(mockRefreshEntitlements.callCount, 1)

    // Add entitlements
    mockRefreshEntitlements.entitlements = [
      Entitlement(id: "ent_1", feature: "premium", lookupKey: "premium")
    ]

    // Check with force refresh
    let hasAfterRefresh = try await entitlementManager.isEntitlementActive(
      lookupKey: "premium",
      forceRefresh: true
    )
    XCTAssertTrue(hasAfterRefresh)
    XCTAssertEqual(mockRefreshEntitlements.callCount, 2)
  }

  // MARK: - Entitlement Change Callback Tests

  func testEntitlementsChangedCallbackOnChange() async throws {
    let expectation = self.expectation(description: "Entitlements changed callback")
    var receivedEntitlements: [Entitlement] = []

    entitlementManager.addEntitlementsChangedCallback { entitlements in
      receivedEntitlements = entitlements
      expectation.fulfill()
    }

    let newEntitlements = [
      Entitlement(id: "ent_1", feature: "new_feature", lookupKey: "new_key")
    ]

    mockRefreshEntitlements.entitlements = newEntitlements
    _ = try await entitlementManager.getActiveEntitlements()

    await fulfillment(of: [expectation], timeout: 1.0)

    XCTAssertEqual(receivedEntitlements.count, 1)
    XCTAssertEqual(receivedEntitlements[0].id, "ent_1")
  }

  func testEntitlementsChangedCallbackNotCalledOnNoChange() async throws {
    let expectation = self.expectation(description: "Callback should not be called")
    expectation.isInverted = true

    let initialEntitlements = [
      Entitlement(id: "ent_1", feature: "feature", lookupKey: "key")
    ]

    mockRefreshEntitlements.entitlements = initialEntitlements

    // First call to populate entitlements (now works without forceRefresh)
    _ = try await entitlementManager.getActiveEntitlements()

    // Add callback after initial population
    entitlementManager.addEntitlementsChangedCallback { _ in
      expectation.fulfill()
    }

    // Second call with same data - should not trigger callback
    _ = try await entitlementManager.getActiveEntitlements()

    await fulfillment(of: [expectation], timeout: 0.5)
  }

  func testMultipleEntitlementsChangedCallbacks() async throws {
    let expectation1 = self.expectation(description: "First callback")
    let expectation2 = self.expectation(description: "Second callback")

    var callback1Called = false
    var callback2Called = false

    entitlementManager.addEntitlementsChangedCallback { _ in
      callback1Called = true
      expectation1.fulfill()
    }

    entitlementManager.addEntitlementsChangedCallback { _ in
      callback2Called = true
      expectation2.fulfill()
    }

    let entitlements = [Entitlement(id: "ent_1", feature: "feature", lookupKey: "key")]
    mockRefreshEntitlements.entitlements = entitlements

    _ = try await entitlementManager.getActiveEntitlements()

    await fulfillment(of: [expectation1, expectation2], timeout: 1.0)

    XCTAssertTrue(callback1Called)
    XCTAssertTrue(callback2Called)
  }

  func testRemoveAllEntitlementsChangedCallbacks() async throws {
    let expectation = self.expectation(description: "Callback should not be called after removal")
    expectation.isInverted = true

    entitlementManager.addEntitlementsChangedCallback { _ in
      expectation.fulfill()
    }

    // Remove all callbacks
    entitlementManager.removeAllEntitlementsChangedCallbacks()

    let entitlements = [Entitlement(id: "ent_1", feature: "feature", lookupKey: "key")]
    mockRefreshEntitlements.entitlements = entitlements

    _ = try await entitlementManager.getActiveEntitlements()

    await fulfillment(of: [expectation], timeout: 0.5)
  }

  // MARK: - Error Handling Tests

  func testRefreshEntitlementsError() async {
    mockRefreshEntitlements.shouldThrow = true

    do {
      _ = try await entitlementManager.getActiveEntitlements()
      XCTFail("Should have thrown an error")
    } catch {
      let nsError = error as NSError
      XCTAssertTrue(nsError.localizedDescription.contains("Mock refresh error"))
    }
  }

  func testIsEntitlementActiveError() async {
    mockRefreshEntitlements.shouldThrow = true

    do {
      _ = try await entitlementManager.isEntitlementActive(lookupKey: "any_key")
      XCTFail("Should have thrown an error")
    } catch {
      let nsError = error as NSError
      XCTAssertTrue(nsError.localizedDescription.contains("Mock refresh error"))
    }
  }

  // MARK: - Entitlement Change Detection Tests

  func testEntitlementsChangeDetectionSameEntitlements() async throws {
    let entitlements = [
      Entitlement(id: "ent_1", feature: "feature_1", lookupKey: "key_1"),
      Entitlement(id: "ent_2", feature: "feature_2", lookupKey: "key_2"),
    ]

    mockRefreshEntitlements.entitlements = entitlements

    let expectation = self.expectation(description: "Callback should not be called")
    expectation.isInverted = true

    // First call (now works without forceRefresh)
    _ = try await entitlementManager.getActiveEntitlements()

    // Add callback after initial population
    entitlementManager.addEntitlementsChangedCallback { _ in
      expectation.fulfill()
    }

    // Second call with same entitlements - should not trigger callback
    _ = try await entitlementManager.getActiveEntitlements()

    await fulfillment(of: [expectation], timeout: 0.5)
  }

  func testEntitlementsChangeDetectionDifferentCount() async throws {
    let initialEntitlements = [
      Entitlement(id: "ent_1", feature: "feature_1", lookupKey: "key_1")
    ]

    let updatedEntitlements = [
      Entitlement(id: "ent_1", feature: "feature_1", lookupKey: "key_1"),
      Entitlement(id: "ent_2", feature: "feature_2", lookupKey: "key_2"),
    ]

    mockRefreshEntitlements.entitlements = initialEntitlements
    _ = try await entitlementManager.getActiveEntitlements()

    let expectation = self.expectation(description: "Callback should be called for count change")

    entitlementManager.addEntitlementsChangedCallback { entitlements in
      XCTAssertEqual(entitlements.count, 2)
      expectation.fulfill()
    }

    mockRefreshEntitlements.entitlements = updatedEntitlements
    _ = try await entitlementManager.getActiveEntitlements(forceRefresh: true)

    await fulfillment(of: [expectation], timeout: 1.0)
  }

  func testEntitlementsChangeDetectionDifferentIds() async throws {
    let initialEntitlements = [
      Entitlement(id: "ent_1", feature: "feature_1", lookupKey: "key_1")
    ]

    let updatedEntitlements = [
      Entitlement(id: "ent_2", feature: "feature_1", lookupKey: "key_1")  // Different ID
    ]

    mockRefreshEntitlements.entitlements = initialEntitlements
    _ = try await entitlementManager.getActiveEntitlements()

    let expectation = self.expectation(description: "Callback should be called for ID change")

    entitlementManager.addEntitlementsChangedCallback { entitlements in
      XCTAssertEqual(entitlements[0].id, "ent_2")
      expectation.fulfill()
    }

    mockRefreshEntitlements.entitlements = updatedEntitlements
    _ = try await entitlementManager.getActiveEntitlements(forceRefresh: true)

    await fulfillment(of: [expectation], timeout: 1.0)
  }
}

// MARK: - Entitlement Model Tests

final class EntitlementTests: XCTestCase {

  func testEntitlementInitialization() {
    let entitlement = Entitlement(
      id: "ent_test_123",
      feature: "premium_access",
      lookupKey: "premium"
    )

    XCTAssertEqual(entitlement.id, "ent_test_123")
    XCTAssertEqual(entitlement.feature, "premium_access")
    XCTAssertEqual(entitlement.lookupKey, "premium")
  }

  func testEntitlementCodable() throws {
    let originalEntitlement = Entitlement(
      id: "ent_codable_test",
      feature: "test_feature",
      lookupKey: "test_key"
    )

    // Encode
    let encoder = JSONEncoder()
    let data = try encoder.encode(originalEntitlement)

    // Decode
    let decoder = JSONDecoder()
    let decodedEntitlement = try decoder.decode(Entitlement.self, from: data)

    XCTAssertEqual(originalEntitlement.id, decodedEntitlement.id)
    XCTAssertEqual(originalEntitlement.feature, decodedEntitlement.feature)
    XCTAssertEqual(originalEntitlement.lookupKey, decodedEntitlement.lookupKey)
  }

  func testEntitlementIdentifiable() {
    let entitlement1 = Entitlement(id: "ent_1", feature: "feature_1", lookupKey: "key_1")
    let entitlement2 = Entitlement(id: "ent_2", feature: "feature_2", lookupKey: "key_2")

    XCTAssertEqual(entitlement1.id, "ent_1")
    XCTAssertEqual(entitlement2.id, "ent_2")
    XCTAssertNotEqual(entitlement1.id, entitlement2.id)
  }
}

// MARK: - Mock Classes

class MockRefreshEntitlements {
  var entitlements: [Entitlement] = []
  var callCount = 0
  var shouldThrow = false

  lazy var refreshEntitlements: EntitlementManager.RefreshEntitlements = { [weak self] in
    guard let self = self else {
      throw NSError(
        domain: "MockError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Self is nil"])
    }

    self.callCount += 1

    if self.shouldThrow {
      throw NSError(
        domain: "MockError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock refresh error"])
    }

    return self.entitlements
  }
}
