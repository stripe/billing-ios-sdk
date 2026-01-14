import XCTest

@testable import BillingSDK

// MARK: - UB Models Tests

final class UBModelsTests: XCTestCase {

  // MARK: - UBCustomerSessionDetails Tests

  func testUBCustomerSessionDetailsInitialization() {
    let expiresAt = Date().addingTimeInterval(3600)
    let sessionDetails = UBCustomerSessionDetails(
      customer: "cus_test_123",
      clientSecret: "cs_test_secret",
      expiresAt: expiresAt
    )

    XCTAssertEqual(sessionDetails.customer, "cus_test_123")
    XCTAssertEqual(sessionDetails.clientSecret, "cs_test_secret")
    XCTAssertEqual(sessionDetails.expiresAt, expiresAt)
  }

  func testUBCustomerSessionDetailsCodable() throws {
    let expiresAt = Date().addingTimeInterval(3600)
    let originalDetails = UBCustomerSessionDetails(
      customer: "cus_codable_test",
      clientSecret: "cs_codable_secret",
      expiresAt: expiresAt
    )

    // Encode
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    let data = try encoder.encode(originalDetails)

    // Decode
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let decodedDetails = try decoder.decode(UBCustomerSessionDetails.self, from: data)

    XCTAssertEqual(originalDetails.customer, decodedDetails.customer)
    XCTAssertEqual(originalDetails.clientSecret, decodedDetails.clientSecret)
    XCTAssertEqual(
      originalDetails.expiresAt.timeIntervalSince1970,
      decodedDetails.expiresAt.timeIntervalSince1970, accuracy: 1.0)
  }

  // MARK: - UBError Tests

  func testUBErrorInitialization() {
    let error = UBError(type: "authentication_error", message: "Invalid credentials")

    XCTAssertEqual(error.type, "authentication_error")
    XCTAssertEqual(error.message, "Invalid credentials")
  }

  func testUBErrorWithNilMessage() {
    let error = UBError(type: "unknown_error", message: nil)

    XCTAssertEqual(error.type, "unknown_error")
    XCTAssertNil(error.message)
  }

  func testUBErrorCodable() throws {
    let originalError = UBError(type: "validation_error", message: "Required field missing")

    let encoder = JSONEncoder()
    let data = try encoder.encode(originalError)

    let decoder = JSONDecoder()
    let decodedError = try decoder.decode(UBError.self, from: data)

    XCTAssertEqual(originalError.type, decodedError.type)
    XCTAssertEqual(originalError.message, decodedError.message)
  }

  // MARK: - UBErrorResponse Tests

  func testUBErrorResponseInitialization() {
    let error = UBError(type: "rate_limit_error", message: "Too many requests")
    let errorResponse = UBErrorResponse(error: error)

    XCTAssertEqual(errorResponse.error.type, "rate_limit_error")
    XCTAssertEqual(errorResponse.error.message, "Too many requests")
  }

  func testUBErrorResponseCodable() throws {
    let error = UBError(type: "api_error", message: "Service unavailable")
    let originalResponse = UBErrorResponse(error: error)

    let encoder = JSONEncoder()
    let data = try encoder.encode(originalResponse)

    let decoder = JSONDecoder()
    let decodedResponse = try decoder.decode(UBErrorResponse.self, from: data)

    XCTAssertEqual(originalResponse.error.type, decodedResponse.error.type)
    XCTAssertEqual(originalResponse.error.message, decodedResponse.error.message)
  }
}

// MARK: - Stripe Models Tests

final class StripeModelsTests: XCTestCase {

  // MARK: - StripeError Tests

  func testStripeErrorInitialization() {
    let error = StripeError(message: "Your card was declined.", type: "card_error")

    XCTAssertEqual(error.message, "Your card was declined.")
    XCTAssertEqual(error.type, "card_error")
  }

  func testStripeErrorCodable() throws {
    let originalError = StripeError(message: "Invalid API key.", type: "authentication_error")

    let encoder = JSONEncoder()
    let data = try encoder.encode(originalError)

    let decoder = JSONDecoder()
    let decodedError = try decoder.decode(StripeError.self, from: data)

    XCTAssertEqual(originalError.message, decodedError.message)
    XCTAssertEqual(originalError.type, decodedError.type)
  }

  // MARK: - StripeErrorResponse Tests

  func testStripeErrorResponseInitialization() {
    let error = StripeError(message: "Invalid request", type: "invalid_request_error")
    let errorResponse = StripeErrorResponse(error: error)

    XCTAssertEqual(errorResponse.error.message, "Invalid request")
    XCTAssertEqual(errorResponse.error.type, "invalid_request_error")
  }

  // MARK: - StripeCustomerSessionClaimResponse Tests

  func testStripeCustomerSessionClaimResponseInitialization() {
    let expiryDate = Date().addingTimeInterval(3600)
    let response = StripeCustomerSessionClaimResponse(
      api_key: "ek_test_ephemeral_key", api_key_expiry: expiryDate, components: nil)

    XCTAssertEqual(response.api_key, "ek_test_ephemeral_key")
    XCTAssertEqual(response.api_key_expiry, expiryDate)
  }

  func testStripeCustomerSessionClaimResponseCodable() throws {
    let expiryDate = Date().addingTimeInterval(3600)
    let originalResponse = StripeCustomerSessionClaimResponse(
      api_key: "ek_test_codable", api_key_expiry: expiryDate, components: nil)

    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    let data = try encoder.encode(originalResponse)

    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let decodedResponse = try decoder.decode(StripeCustomerSessionClaimResponse.self, from: data)

    XCTAssertEqual(originalResponse.api_key, decodedResponse.api_key)
    XCTAssertEqual(
      originalResponse.api_key_expiry.timeIntervalSince1970,
      decodedResponse.api_key_expiry.timeIntervalSince1970, accuracy: 1.0)
  }

  // MARK: - StripeActiveEntitlement Tests

  func testStripeActiveEntitlementInitialization() {
    let entitlement = StripeActiveEntitlement(
      id: "ent_test_123",
      object: "entitlement.active_entitlement",
      feature: "premium_access",
      lookup_key: "premium",
      livemode: false
    )

    XCTAssertEqual(entitlement.id, "ent_test_123")
    XCTAssertEqual(entitlement.object, "entitlement.active_entitlement")
    XCTAssertEqual(entitlement.feature, "premium_access")
    XCTAssertEqual(entitlement.lookup_key, "premium")
    XCTAssertFalse(entitlement.livemode)
  }

  func testStripeActiveEntitlementCodable() throws {
    let originalEntitlement = StripeActiveEntitlement(
      id: "ent_codable_test",
      object: "entitlement.active_entitlement",
      feature: "pro_access",
      lookup_key: "pro",
      livemode: true
    )

    let encoder = JSONEncoder()
    let data = try encoder.encode(originalEntitlement)

    let decoder = JSONDecoder()
    let decodedEntitlement = try decoder.decode(StripeActiveEntitlement.self, from: data)

    XCTAssertEqual(originalEntitlement.id, decodedEntitlement.id)
    XCTAssertEqual(originalEntitlement.object, decodedEntitlement.object)
    XCTAssertEqual(originalEntitlement.feature, decodedEntitlement.feature)
    XCTAssertEqual(originalEntitlement.lookup_key, decodedEntitlement.lookup_key)
    XCTAssertEqual(originalEntitlement.livemode, decodedEntitlement.livemode)
  }

  // MARK: - StripeActiveEntitlementsListResponse Tests

  func testStripeActiveEntitlementsListResponseInitialization() {
    let entitlement1 = StripeActiveEntitlement(
      id: "ent_1",
      object: "entitlement.active_entitlement",
      feature: "feature_1",
      lookup_key: "key_1",
      livemode: false
    )

    let entitlement2 = StripeActiveEntitlement(
      id: "ent_2",
      object: "entitlement.active_entitlement",
      feature: "feature_2",
      lookup_key: "key_2",
      livemode: false
    )

    let listResponse = StripeActiveEntitlementsListResponse(
      object: "list",
      url: "/v1/entitlements/active_entitlements",
      has_more: false,
      data: [entitlement1, entitlement2]
    )

    XCTAssertEqual(listResponse.object, "list")
    XCTAssertEqual(listResponse.url, "/v1/entitlements/active_entitlements")
    XCTAssertFalse(listResponse.has_more)
    XCTAssertEqual(listResponse.data.count, 2)
    XCTAssertEqual(listResponse.data[0].id, "ent_1")
    XCTAssertEqual(listResponse.data[1].id, "ent_2")
  }

  // MARK: - StripeCustomerPortalSession Tests

  func testStripeCustomerPortalSessionInitialization() {
    let session = StripeCustomerPortalSession(
      id: "bps_test_123",
      object: "billing_portal.session",
      created: Date().timeIntervalSince1970,
      customer: "cus_test_123",
      livemode: false,
      return_url: "https://example.com/return",
      url: "https://billing.stripe.com/p/session_123"
    )

    XCTAssertEqual(session.id, "bps_test_123")
    XCTAssertEqual(session.object, "billing_portal.session")
    XCTAssertEqual(session.customer, "cus_test_123")
    XCTAssertFalse(session.livemode)
    XCTAssertEqual(session.return_url, "https://example.com/return")
    XCTAssertEqual(session.url, "https://billing.stripe.com/p/session_123")
  }

  func testStripeCustomerPortalSessionWithNilReturnUrl() {
    let session = StripeCustomerPortalSession(
      id: "bps_test_nil",
      object: "billing_portal.session",
      created: Date().timeIntervalSince1970,
      customer: "cus_test_nil",
      livemode: true,
      return_url: nil,
      url: "https://billing.stripe.com/p/session_nil"
    )

    XCTAssertEqual(session.id, "bps_test_nil")
    XCTAssertTrue(session.livemode)
    XCTAssertNil(session.return_url)
  }

  // MARK: - Stripe Branding Settings Tests

  func testStripeBrandingSettingsStructure() {
    // This would typically be part of a larger buy button response
    // but we can test the structure in isolation
    let brandingSettings = StripeBrandingSettings(
      background_color: "#FFFFFF",
      border_style: "solid",
      button_color: "#5469D4",
      font_family: "Inter"
    )

    XCTAssertEqual(brandingSettings.background_color, "#FFFFFF")
    XCTAssertEqual(brandingSettings.border_style, "solid")
    XCTAssertEqual(brandingSettings.button_color, "#5469D4")
    XCTAssertEqual(brandingSettings.font_family, "Inter")
  }

  // MARK: - Stripe Recurring Tests

  func testStripeRecurringStructure() {
    let recurring = StripeRecurring(
      aggregate_usage: "sum",
      interval: "month",
      interval_count: 1,
      meter: nil,
      trial_period_days: 7,
      usage_type: "licensed"
    )

    XCTAssertEqual(recurring.aggregate_usage, "sum")
    XCTAssertEqual(recurring.interval, "month")
    XCTAssertEqual(recurring.interval_count, 1)
    XCTAssertNil(recurring.meter)
    XCTAssertEqual(recurring.trial_period_days, 7)
    XCTAssertEqual(recurring.usage_type, "licensed")
  }

  func testStripeRecurringWithNilValues() {
    let recurring = StripeRecurring(
      aggregate_usage: nil,
      interval: "year",
      interval_count: 1,
      meter: nil,
      trial_period_days: nil,
      usage_type: "licensed"
    )

    XCTAssertNil(recurring.aggregate_usage)
    XCTAssertEqual(recurring.interval, "year")
    XCTAssertEqual(recurring.interval_count, 1)
    XCTAssertNil(recurring.meter)
    XCTAssertNil(recurring.trial_period_days)
    XCTAssertEqual(recurring.usage_type, "licensed")
  }

  // MARK: - Complex Stripe Model Integration Tests

  func testStripeLineItemGroupStructure() {
    let lineItemGroup = StripeLineItemGroup(
      amount_total: "1999",
      currency: "usd",
      line_items: [],
      trial_period_days: 14
    )

    XCTAssertEqual(lineItemGroup.amount_total, "1999")
    XCTAssertEqual(lineItemGroup.currency, "usd")
    XCTAssertEqual(lineItemGroup.line_items.count, 0)
    XCTAssertEqual(lineItemGroup.trial_period_days, 14)
  }

  func testStripeBuyButtonProductStructure() {
    let product = StripeBuyButtonProduct(
      id: "prod_test_123",
      object: "product",
      active: true,
      addons: nil,
      attributes: ["size", "color"],
      description: "Premium subscription plan",
      images: ["https://example.com/image.png"],
      livemode: false,
      name: "Premium Plan",
      unit_label: "license",
      url: "https://example.com/product"
    )

    XCTAssertEqual(product.id, "prod_test_123")
    XCTAssertEqual(product.object, "product")
    XCTAssertTrue(product.active)
    XCTAssertNil(product.addons)
    XCTAssertEqual(product.attributes, ["size", "color"])
    XCTAssertEqual(product.description, "Premium subscription plan")
    XCTAssertEqual(product.images, ["https://example.com/image.png"])
    XCTAssertFalse(product.livemode)
    XCTAssertEqual(product.name, "Premium Plan")
    XCTAssertEqual(product.unit_label, "license")
    XCTAssertEqual(product.url, "https://example.com/product")
  }

  // MARK: - JSON Decoding Integration Tests

  func testStripeActiveEntitlementJSONDecoding() throws {
    let jsonString = """
      {
          "id": "ent_test_json",
          "object": "entitlement.active_entitlement",
          "feature": "json_feature",
          "lookup_key": "json_key",
          "livemode": false
      }
      """

    let jsonData = jsonString.data(using: .utf8)!
    let decoder = JSONDecoder()
    let entitlement = try decoder.decode(StripeActiveEntitlement.self, from: jsonData)

    XCTAssertEqual(entitlement.id, "ent_test_json")
    XCTAssertEqual(entitlement.feature, "json_feature")
    XCTAssertEqual(entitlement.lookup_key, "json_key")
    XCTAssertFalse(entitlement.livemode)
  }

  func testStripeErrorResponseJSONDecoding() throws {
    let jsonString = """
      {
          "error": {
              "message": "Invalid API key provided",
              "type": "invalid_request_error"
          }
      }
      """

    let jsonData = jsonString.data(using: .utf8)!
    let decoder = JSONDecoder()
    let errorResponse = try decoder.decode(StripeErrorResponse.self, from: jsonData)

    XCTAssertEqual(errorResponse.error.message, "Invalid API key provided")
    XCTAssertEqual(errorResponse.error.type, "invalid_request_error")
  }

  func testStripeBuyButtonResponseDecodingWithMissingFeatureFlags() throws {
    let jsonString = """
      {
        "id": "bb_test_123",
        "object": "buy_button",
        "active": true,
        "branding_settings": {
          "background_color": "#FFFFFF",
          "border_style": "solid",
          "button_color": "#5469D4",
          "font_family": "Inter"
        },
        "call_to_action": null,
        "checkout_url": "https://checkout.example/bb_test_123",
        "is_sandbox_merchant": false,
        "layout": "button",
        "line_item_group": {
          "amount_total": "1999",
          "currency": "usd",
          "line_items": [
            {
              "id": "li_123",
              "object": "item",
              "amount_subtotal": 1999,
              "amount_total": 1999,
              "price": {
                "id": "price_123",
                "object": "price",
                "active": true,
                "billing_scheme": "per_unit",
                "currency": "usd",
                "custom_unit_amount": null,
                "livemode": false,
                "product": {
                  "id": "prod_123",
                  "object": "product",
                  "active": true,
                  "addons": null,
                  "attributes": [],
                  "description": null,
                  "images": [],
                  "livemode": false,
                  "name": "Premium",
                  "unit_label": null,
                  "url": null
                },
                "recurring": {
                  "aggregate_usage": null,
                  "interval": "month",
                  "interval_count": 1,
                  "meter": null,
                  "trial_period_days": null,
                  "usage_type": "licensed"
                },
                "tax_behavior": "unspecified",
                "tiers_mode": null,
                "transform_quantity": null,
                "type": "recurring",
                "unit_amount": 1999,
                "unit_amount_decimal": "1999"
              }
            }
          ],
          "trial_period_days": null
        },
        "livemode": false,
        "locale": "en",
        "merchant_id": "acct_123",
        "show_supported_payment_methods": true,
        "submit_type": "buy",
        "supported_payment_methods": ["card"],
        "supported_wallets": [],
        "using_merchant_branding_settings": false
      }
      """

    let jsonData = jsonString.data(using: .utf8)!
    let decoder = JSONDecoder()
    let decoded = try decoder.decode(StripeBuyButtonResponse.self, from: jsonData)

    XCTAssertEqual(decoded.id, "bb_test_123")
    XCTAssertTrue(decoded.active)
    XCTAssertNil(decoded.feature_flags)
  }

  func testStripeFeatureFlagsDecodingDefaultsMissingKeysToFalse() throws {
    let jsonString = """
      {}
      """

    let jsonData = jsonString.data(using: .utf8)!
    let decoder = JSONDecoder()
    let decoded = try decoder.decode(StripeFeatureFlags.self, from: jsonData)

    XCTAssertFalse(decoded.use_optimized_images)
    XCTAssertFalse(decoded.enable_yearly_as_monthly_price_display)
    XCTAssertFalse(decoded.enable_cashapp_afterpay_logo)
  }
}
