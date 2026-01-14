import Foundation

internal struct StripeErrorResponse: Codable {
  internal let error: StripeError

  internal init(error: StripeError) {
    self.error = error
  }
}

internal struct StripeError: Codable {
  internal let message: String
  internal let type: String
  internal let code: String?
  internal let doc_url: String?
  internal let request_log_url: String?

  internal init(
    message: String, type: String, code: String? = nil, doc_url: String? = nil,
    request_log_url: String? = nil
  ) {
    self.message = message
    self.type = type
    self.code = code
    self.doc_url = doc_url
    self.request_log_url = request_log_url
  }
}

internal struct StripeCustomerSessionClaimResponse: Codable {
  internal let api_key: String
  internal let api_key_expiry: Date
  internal let components: StripeCustomerSessionComponents?

  internal init(api_key: String, api_key_expiry: Date, components: StripeCustomerSessionComponents?)
  {
    self.api_key = api_key
    self.api_key_expiry = api_key_expiry
    self.components = components
  }
}

internal struct StripeCustomerSessionComponents: Codable {
  internal let active_entitlements: StripeComponentFlag?
  internal let buy_button: StripeComponentFlag?
  internal let customer_portal: StripeComponentFlag?
}

internal struct StripeComponentFlag: Codable {
  internal let enabled: Bool
}

internal struct StripeBuyButtonResponse: Codable {
  internal let id: String
  internal let object: String
  internal let active: Bool
  internal let branding_settings: StripeBrandingSettings
  internal let call_to_action: String?
  internal let checkout_url: String
  internal let feature_flags: StripeFeatureFlags?
  internal let is_sandbox_merchant: Bool
  internal let layout: String
  internal let line_item_group: StripeLineItemGroup
  internal let livemode: Bool
  internal let locale: String
  internal let merchant_id: String
  internal let show_supported_payment_methods: Bool
  internal let submit_type: String
  internal let supported_payment_methods: [String]
  internal let supported_wallets: [String]
  internal let using_merchant_branding_settings: Bool
}

internal struct StripeBrandingSettings: Codable {
  internal let background_color: String
  internal let border_style: String
  internal let button_color: String
  internal let font_family: String
}

internal struct StripeFeatureFlags: Codable {
  internal let use_optimized_images: Bool
  internal let enable_yearly_as_monthly_price_display: Bool
  internal let enable_cashapp_afterpay_logo: Bool

  internal init(
    use_optimized_images: Bool,
    enable_yearly_as_monthly_price_display: Bool,
    enable_cashapp_afterpay_logo: Bool
  ) {
    self.use_optimized_images = use_optimized_images
    self.enable_yearly_as_monthly_price_display = enable_yearly_as_monthly_price_display
    self.enable_cashapp_afterpay_logo = enable_cashapp_afterpay_logo
  }

  internal init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    self.use_optimized_images =
      try container.decodeIfPresent(Bool.self, forKey: .use_optimized_images) ?? false
    self.enable_yearly_as_monthly_price_display =
      try container.decodeIfPresent(Bool.self, forKey: .enable_yearly_as_monthly_price_display)
      ?? false
    self.enable_cashapp_afterpay_logo =
      try container.decodeIfPresent(Bool.self, forKey: .enable_cashapp_afterpay_logo) ?? false
  }
}

internal struct StripeLineItemGroup: Codable {
  internal let amount_total: String
  internal let currency: String
  internal let line_items: [StripeLineItem]
  internal let trial_period_days: Int?
}

internal struct StripeLineItem: Codable {
  internal let id: String
  internal let object: String
  internal let amount_subtotal: Int
  internal let amount_total: Int
  internal let price: StripePrice
}

internal struct StripePrice: Codable {
  internal let id: String
  internal let object: String
  internal let active: Bool
  internal let billing_scheme: String
  internal let currency: String
  internal let custom_unit_amount: String?
  internal let livemode: Bool
  internal let product: StripeBuyButtonProduct
  internal let recurring: StripeRecurring
  internal let tax_behavior: String
  internal let tiers_mode: String?
  internal let transform_quantity: String?
  internal let type: String
  internal let unit_amount: Int
  internal let unit_amount_decimal: String
}

internal struct StripeBuyButtonProduct: Codable {
  internal let id: String
  internal let object: String
  internal let active: Bool
  internal let addons: String?
  internal let attributes: [String]
  internal let description: String?
  internal let images: [String]
  internal let livemode: Bool
  internal let name: String
  internal let unit_label: String?
  internal let url: String?
}

internal struct StripeRecurring: Codable {
  internal let aggregate_usage: String?
  internal let interval: String
  internal let interval_count: Int
  internal let meter: String?
  internal let trial_period_days: Int?
  internal let usage_type: String
}

internal struct StripeActiveEntitlement: Codable {
  internal let id: String
  internal let object: String
  internal let feature: String
  internal let lookup_key: String
  internal let livemode: Bool

  internal init(id: String, object: String, feature: String, lookup_key: String, livemode: Bool) {
    self.id = id
    self.object = object
    self.feature = feature
    self.lookup_key = lookup_key
    self.livemode = livemode
  }
}

internal struct StripeActiveEntitlementsListResponse: Codable {
  internal let object: String
  internal let url: String
  internal let has_more: Bool
  internal let data: [StripeActiveEntitlement]

  internal init(object: String, url: String, has_more: Bool, data: [StripeActiveEntitlement]) {
    self.object = object
    self.url = url
    self.has_more = has_more
    self.data = data
  }
}

internal struct StripeCustomerPortalSession: Codable {
  internal let id: String
  internal let object: String
  internal let created: TimeInterval
  internal let customer: String
  internal let livemode: Bool
  internal let return_url: String?
  internal let url: String

  internal init(
    id: String, object: String, created: TimeInterval, customer: String, livemode: Bool,
    return_url: String?, url: String
  ) {
    self.id = id
    self.object = object
    self.created = created
    self.customer = customer
    self.livemode = livemode
    self.return_url = return_url
    self.url = url
  }
}
