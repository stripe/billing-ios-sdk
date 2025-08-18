import XCTest

@testable import BillingSDK

final class BuyButtonTests: XCTestCase {

  var sampleBuyButton: BuyButton!

  override func setUp() {
    super.setUp()

    sampleBuyButton = BuyButton(
      id: "buy_btn_test_123",
      active: true,
      checkoutUrl: "https://checkout.stripe.com/c/pay/cs_test_123",
      brandingSettings: BrandingConfiguration(
        backgroundColor: "#FFFFFF",
        buttonColor: "#5469D4",
        borderStyle: "solid",
        fontFamily: "Inter"
      ),
      layout: .button,
      locale: "en-US",
      lineItemGroup: LineItemGroup(
        amount_total: "1999",
        currency: "USD",
        lineItems: [
          LineItem(
            price: Price(
              product: Product(name: "Premium Plan"),
              recurring: Recurring(interval: "month", interval_count: 1)
            )
          )
        ],
        trialPeriodDays: 7
      ),
      submitType: .subscribe,
      callToAction: nil,
      ephemeralKeyProvider: nil
    )
  }

  override func tearDown() {
    sampleBuyButton = nil
    super.tearDown()
  }

  // MARK: - BuyButton Model Tests

  func testBuyButtonInitialization() {
    XCTAssertEqual(sampleBuyButton.id, "buy_btn_test_123")
    XCTAssertTrue(sampleBuyButton.active)
    XCTAssertEqual(sampleBuyButton.checkoutUrl, "https://checkout.stripe.com/c/pay/cs_test_123")
    XCTAssertEqual(sampleBuyButton.layout, .button)
    XCTAssertEqual(sampleBuyButton.locale, "en-US")
    XCTAssertEqual(sampleBuyButton.submitType, .subscribe)
    XCTAssertNil(sampleBuyButton.callToAction)
    XCTAssertNil(sampleBuyButton.ephemeralKeyProvider)
  }

  func testBuyButtonWithCustomCallToAction() {
    let customButton = BuyButton(
      id: "buy_btn_custom",
      active: true,
      checkoutUrl: "https://checkout.stripe.com/c/pay/cs_test_custom",
      brandingSettings: sampleBuyButton.brandingSettings,
      layout: .card,
      locale: "en-US",
      lineItemGroup: sampleBuyButton.lineItemGroup,
      submitType: .buy,
      callToAction: "Get Started Now",
      ephemeralKeyProvider: nil
    )

    XCTAssertEqual(customButton.callToAction, "Get Started Now")
    XCTAssertEqual(customButton.layout, .card)
    XCTAssertEqual(customButton.submitType, .buy)
  }

  // MARK: - BuyButton.Layout Tests

  func testLayoutEnumValues() {
    XCTAssertEqual(BuyButton.Layout.button.rawValue, "button")
    XCTAssertEqual(BuyButton.Layout.card.rawValue, "card")
  }

  func testLayoutFromRawValue() {
    XCTAssertEqual(BuyButton.Layout(rawValue: "button"), .button)
    XCTAssertEqual(BuyButton.Layout(rawValue: "card"), .card)
    XCTAssertNil(BuyButton.Layout(rawValue: "invalid"))
  }

  // MARK: - BuyButton.SubmitType Tests

  func testSubmitTypeEnumValues() {
    XCTAssertEqual(BuyButton.SubmitType.buy.rawValue, "buy")
    XCTAssertEqual(BuyButton.SubmitType.book.rawValue, "book")
    XCTAssertEqual(BuyButton.SubmitType.donate.rawValue, "donate")
    XCTAssertEqual(BuyButton.SubmitType.subscribe.rawValue, "subscribe")
    XCTAssertEqual(BuyButton.SubmitType.startTrial.rawValue, "start_trial")
  }

  func testSubmitTypeFromRawValue() {
    XCTAssertEqual(BuyButton.SubmitType(rawValue: "buy"), .buy)
    XCTAssertEqual(BuyButton.SubmitType(rawValue: "book"), .book)
    XCTAssertEqual(BuyButton.SubmitType(rawValue: "donate"), .donate)
    XCTAssertEqual(BuyButton.SubmitType(rawValue: "subscribe"), .subscribe)
    XCTAssertEqual(BuyButton.SubmitType(rawValue: "start_trial"), .startTrial)
    XCTAssertNil(BuyButton.SubmitType(rawValue: "invalid"))
  }

  // MARK: - BrandingConfiguration Tests

  func testBrandingConfigurationInitialization() {
    let branding = BrandingConfiguration(
      backgroundColor: "#000000",
      buttonColor: "#FF0000",
      borderStyle: "none",
      fontFamily: "Arial"
    )

    XCTAssertEqual(branding.backgroundColor, "#000000")
    XCTAssertEqual(branding.buttonColor, "#FF0000")
    XCTAssertEqual(branding.borderStyle, "none")
    XCTAssertEqual(branding.fontFamily, "Arial")
  }

  func testBrandingConfigurationWithNilFontFamily() {
    let branding = BrandingConfiguration(
      backgroundColor: "#FFFFFF",
      buttonColor: "#0000FF",
      borderStyle: "solid",
      fontFamily: nil
    )

    XCTAssertNil(branding.fontFamily)
  }

  // MARK: - LineItemGroup Tests

  func testLineItemGroupValues() {
    let lineItemGroup = sampleBuyButton.lineItemGroup

    XCTAssertEqual(lineItemGroup.amount_total, "1999")
    XCTAssertEqual(lineItemGroup.currency, "USD")
    XCTAssertEqual(lineItemGroup.lineItems.count, 1)
    XCTAssertEqual(lineItemGroup.trialPeriodDays, 7)
  }

  // MARK: - LineItem Tests

  func testLineItemStructure() {
    guard let firstLineItem = sampleBuyButton.lineItemGroup.lineItems.first else {
      XCTFail("No line items found")
      return
    }

    XCTAssertEqual(firstLineItem.price.product.name, "Premium Plan")
    XCTAssertEqual(firstLineItem.price.recurring.interval, "month")
    XCTAssertEqual(firstLineItem.price.recurring.interval_count, 1)
  }

  // MARK: - Product Tests

  func testProductInitialization() {
    let product = Product(name: "Test Product")
    XCTAssertEqual(product.name, "Test Product")
  }

  // MARK: - Recurring Tests

  func testRecurringInitialization() {
    let recurring = Recurring(interval: "year", interval_count: 2)
    XCTAssertEqual(recurring.interval, "year")
    XCTAssertEqual(recurring.interval_count, 2)
  }

  // MARK: - Price Tests

  func testPriceStructure() {
    let product = Product(name: "Annual Plan")
    let recurring = Recurring(interval: "year", interval_count: 1)
    let price = Price(product: product, recurring: recurring)

    XCTAssertEqual(price.product.name, "Annual Plan")
    XCTAssertEqual(price.recurring.interval, "year")
    XCTAssertEqual(price.recurring.interval_count, 1)
  }

  // MARK: - EphemeralKeyProvider Tests

  func testEphemeralKeyProviderAsync() async throws {
    let expectation = self.expectation(description: "Ephemeral key provider called")

    let buttonWithEphemeralKey = BuyButton(
      id: "buy_btn_with_key",
      active: true,
      checkoutUrl: "https://checkout.stripe.com/c/pay/cs_test_with_key",
      brandingSettings: sampleBuyButton.brandingSettings,
      layout: .button,
      locale: "en-US",
      lineItemGroup: sampleBuyButton.lineItemGroup,
      submitType: .buy,
      callToAction: nil,
      ephemeralKeyProvider: {
        expectation.fulfill()
        return "ek_test_123"
      }
    )

    if let provider = buttonWithEphemeralKey.ephemeralKeyProvider {
      let key = try await provider()
      XCTAssertEqual(key, "ek_test_123")
    } else {
      XCTFail("Ephemeral key provider should not be nil")
    }

    await fulfillment(of: [expectation], timeout: 1.0)
  }

  func testEphemeralKeyProviderReturnsNil() async throws {
    let buttonWithNilProvider = BuyButton(
      id: "buy_btn_nil_key",
      active: true,
      checkoutUrl: "https://checkout.stripe.com/c/pay/cs_test_nil",
      brandingSettings: sampleBuyButton.brandingSettings,
      layout: .button,
      locale: "en-US",
      lineItemGroup: sampleBuyButton.lineItemGroup,
      submitType: .buy,
      callToAction: nil,
      ephemeralKeyProvider: {
        return nil
      }
    )

    if let provider = buttonWithNilProvider.ephemeralKeyProvider {
      let key = try await provider()
      XCTAssertNil(key)
    } else {
      XCTFail("Ephemeral key provider should not be nil")
    }
  }
}

// MARK: - BuyButtonManager Tests

final class BuyButtonManagerTests: XCTestCase {

  var buyButtonManager: BuyButtonManager!
  var mockLoader: MockBuyButtonLoader!

  override func setUp() {
    super.setUp()

    mockLoader = MockBuyButtonLoader()
    buyButtonManager = BuyButtonManager(
      buyButtonLoader: mockLoader.loadBuyButton,
      cache: InMemoryCache(),
      ephemeralKeyProvider: nil
    )
  }

  override func tearDown() {
    buyButtonManager = nil
    mockLoader = nil
    super.tearDown()
  }

  func testGetBuyButtonCallsLoader() async throws {
    let sampleButton = createSampleBuyButton(id: "buy_btn_test")
    mockLoader.buyButton = sampleButton

    let button = try await buyButtonManager.getBuyButton(id: "buy_btn_test")

    XCTAssertEqual(mockLoader.callCount, 1)
    XCTAssertEqual(mockLoader.lastRequestedId, "buy_btn_test")
    XCTAssertEqual(button.id, "buy_btn_test")
  }

  func testBuyButtonCaching() async throws {
    let sampleButton = createSampleBuyButton(id: "buy_btn_cached")
    mockLoader.buyButton = sampleButton

    // First call
    let button1 = try await buyButtonManager.getBuyButton(id: "buy_btn_cached")
    XCTAssertEqual(mockLoader.callCount, 1)

    // Second call - should use cache (now fixed)
    let button2 = try await buyButtonManager.getBuyButton(id: "buy_btn_cached")

    XCTAssertEqual(button1.id, button2.id)
    // With the fixed caching logic, should still be 1
    XCTAssertEqual(mockLoader.callCount, 1, "Should use cached button on second call")
  }

  func testBuyButtonLoaderError() async {
    mockLoader.shouldThrow = true

    do {
      _ = try await buyButtonManager.getBuyButton(id: "buy_btn_error")
      XCTFail("Should have thrown an error")
    } catch {
      XCTAssertEqual(mockLoader.callCount, 1)
      let nsError = error as NSError
      XCTAssertTrue(nsError.localizedDescription.contains("Mock loader error"))
    }
  }

  private func createSampleBuyButton(id: String) -> BuyButton {
    return BuyButton(
      id: id,
      active: true,
      checkoutUrl: "https://checkout.stripe.com/c/pay/cs_test",
      brandingSettings: BrandingConfiguration(
        backgroundColor: "#FFFFFF",
        buttonColor: "#5469D4",
        borderStyle: "solid",
        fontFamily: nil
      ),
      layout: .button,
      locale: "en-US",
      lineItemGroup: LineItemGroup(
        amount_total: "999",
        currency: "USD",
        lineItems: [
          LineItem(
            price: Price(
              product: Product(name: "Test Product"),
              recurring: Recurring(interval: "month", interval_count: 1)
            )
          )
        ],
        trialPeriodDays: nil
      ),
      submitType: .buy,
      callToAction: nil,
      ephemeralKeyProvider: nil
    )
  }
}

// MARK: - Mock Classes

class MockBuyButtonLoader {
  var buyButton: BuyButton?
  var callCount = 0
  var lastRequestedId: String?
  var shouldThrow = false

  lazy var loadBuyButton: BuyButtonManager.BuyButtonLoader = { [weak self] id in
    guard let self = self else {
      throw NSError(
        domain: "MockError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Self is nil"])
    }

    self.callCount += 1
    self.lastRequestedId = id

    if self.shouldThrow {
      throw NSError(
        domain: "MockError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock loader error"])
    }

    guard let button = self.buyButton else {
      throw NSError(
        domain: "MockError", code: -1, userInfo: [NSLocalizedDescriptionKey: "No mock button set"])
    }

    return button
  }
}
