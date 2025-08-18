import Foundation
import OSLog

/// The primary class for interacting with Stripe Billing features.
public final class BillingSDK {

  /// Fetches customer session details from your backend when the SDK needs to authenticate.
  public typealias CustomerSessionProvider = () async throws -> UBCustomerSessionDetails?

  /// Configuration for the BillingSDK.
  public struct Configuration {
    let publishableKey: String
    let maximumStaleEntitlementsDuration: TimeInterval

    public init(
      publishableKey: String, maximumStaleEntitlementsDuration: TimeInterval
    ) {
      self.publishableKey = publishableKey
      self.maximumStaleEntitlementsDuration = maximumStaleEntitlementsDuration
    }
  }

  private var configuration: Configuration
  private let authManager: AuthManager
  private let entitlementsManager: EntitlementManager
  private let stripeAPI: StripeAPI
  private let buyButtonManager: BuyButtonManager

  /// Creates a new BillingSDK instance.
  public convenience init(configuration: Configuration) {
    self.init(configuration: configuration, cache: UserDefaultsCache())
  }

  /// Internal initializer that allows injecting a cache (useful for tests).
  init(configuration: Configuration, cache: KeyValueCache) {
    self.configuration = configuration
    let stripeAPI = StripeAPI(publishableKey: configuration.publishableKey)

    let authManager = AuthManager(
      refreshAuth: {
        return nil
      },
      mintEphemeralKey: { purpose, apiKey in
        let ephemeralKey = try await stripeAPI.claimCustomerSession(
          clientSecret: apiKey, purpose: purpose.asStripePurpose())
        var enabledPurposes: Set<KeyPurpose> = []
        if let components = ephemeralKey.components {
          if components.buy_button?.enabled == true {
            enabledPurposes.insert(.buyButton)
          }
          if components.customer_portal?.enabled == true {
            enabledPurposes.insert(.customerPortal)
          }
          if components.active_entitlements?.enabled == true {
            enabledPurposes.insert(.entitlements)
          }
        }
        return (
          ApiKey(key: ephemeralKey.api_key, expiresAt: ephemeralKey.api_key_expiry),
          enabledPurposes
        )
      })

    let entitlementsManager = EntitlementManager(
      configuration: EntitlementManagerConfiguration(
        maximumStaleDuration: configuration.maximumStaleEntitlementsDuration),
      refreshEntitlements: {
        let hasSession = try await authManager.hasSessionPresent()
        if !hasSession {
          return []
        }

        let key = try await authManager.getEphemeralKey(purpose: KeyPurpose.entitlements)
        let customerId = try await authManager.getCustomerId()
        let entitlements = try await stripeAPI.getAllEntitlements(
          ephemeralKey: key, forCustomerId: customerId)

        return
          entitlements
          .map { feature in
            Entitlement(
              id: feature.id,
              feature: feature.feature,
              lookupKey: feature.lookup_key
            )
          }
      },
      cache: cache)

    let ephemeralProvider: BuyButton.EphemeralKeyProvider = {
      if !(try await authManager.hasSessionPresent()) {
        return nil
      }
      return try await authManager.getEphemeralKey(purpose: KeyPurpose.buyButton)
    }

    let buyButtonManager = BuyButtonManager(
      buyButtonLoader: { id in
        let buyButtonResponse = try await stripeAPI.fetchBuyButton(id: id)

        let lineItems = buyButtonResponse.line_item_group.line_items.map { lineItem in
          LineItem(
            price: Price(
              product: Product(name: lineItem.price.product.name),
              recurring: Recurring(
                interval: lineItem.price.recurring.interval,
                interval_count: lineItem.price.recurring.interval_count)
            )
          )
        }

        return BuyButton(
          id: buyButtonResponse.id,
          active: buyButtonResponse.active,
          checkoutUrl: buyButtonResponse.checkout_url,
          brandingSettings: BrandingConfiguration(
            backgroundColor: buyButtonResponse.branding_settings.background_color,
            buttonColor: buyButtonResponse.branding_settings.button_color,
            borderStyle: buyButtonResponse.branding_settings.border_style,
            fontFamily: buyButtonResponse.branding_settings.font_family
          ),
          layout: BuyButton.Layout(rawValue: buyButtonResponse.layout) ?? .button,
          locale: buyButtonResponse.locale,
          lineItemGroup: LineItemGroup(
            amount_total: buyButtonResponse.line_item_group.amount_total,
            currency: buyButtonResponse.line_item_group.currency,
            lineItems: lineItems,
            trialPeriodDays: buyButtonResponse.line_item_group.trial_period_days
          ),
          submitType: BuyButton.SubmitType(rawValue: buyButtonResponse.submit_type) ?? .buy,
          callToAction: buyButtonResponse.call_to_action,
          ephemeralKeyProvider: ephemeralProvider
        )
      }, cache: cache, ephemeralKeyProvider: ephemeralProvider)

    self.stripeAPI = stripeAPI
    self.authManager = authManager
    self.entitlementsManager = entitlementsManager
    self.buyButtonManager = buyButtonManager
  }

  /// Clears any in-memory session and caches maintained by the SDK.
  public func reset() async {
    await authManager.reset()
    entitlementsManager.clearCaches()
    buyButtonManager.clearCaches()
  }

  /// Returns a Customer Portal for managing subscriptions and billing.
  ///
  /// Requires the `customer_portal` component enabled on your CustomerSession.
  public func getCustomerPortal(onDismiss: (() -> Void)? = nil) async throws -> CustomerPortal {
    if !(try await self.authManager.hasSessionPresent()) {
      throw BillingSDKError.unauthenticated
    }

    let customerId = try await self.authManager.getCustomerId()
    let key = try await self.authManager.getEphemeralKey(purpose: KeyPurpose.customerPortal)
    let portal = try await stripeAPI.createCustomerPortalSession(
      ephemeralKey: key, customerId: customerId)

    let dismissImpl: (() -> Void) = { [weak self] in
      Task { [weak self] in
        do {
          _ = try await self?.entitlementsManager.getActiveEntitlements(forceRefresh: true)
        } catch {}
      }

      onDismiss?()
    }

    return CustomerPortal(url: portal.url, onDismiss: dismissImpl)
  }

  /// Returns the customer's active entitlements.
  ///
  /// Requires the `entitlements` component enabled on your CustomerSession.
  public func getActiveEntitlements(forceRefresh: Bool = false) async throws -> [Entitlement] {
    return try await self.entitlementsManager.getActiveEntitlements(forceRefresh: forceRefresh)
  }

  /// Returns whether the customer has access to a feature.
  public func hasEntitlement(lookupKey: String, forceRefresh: Bool = false) async throws -> Bool {
    return try await self.entitlementsManager.isEntitlementActive(
      lookupKey: lookupKey, forceRefresh: forceRefresh)
  }

  /// Returns a buy button configuration.
  public func getBuyButton(id: String) async throws -> BuyButton {
    return try await self.buyButtonManager.getBuyButton(id: id)
  }

  /// Registers a callback for entitlement changes.
  public func onEntitlementsChanged(
    _ callback: @escaping EntitlementManager.EntitlementsChangedCallback
  ) {
    entitlementsManager.addEntitlementsChangedCallback(callback)
  }

  /// Removes all entitlement change callbacks.
  public func removeAllEntitlementsChangedCallbacks() {
    entitlementsManager.removeAllEntitlementsChangedCallbacks()
  }

  /// Sets the customer session provider after initialization.
  public func setCustomerSessionProvider(_ provider: @escaping CustomerSessionProvider) {
    Task { [authManager] in
      await authManager.setRefreshAuth({
        do {
          guard let sessionDetails = try await provider() else {
            return nil
          }
          return CustomerSession(
            secret: sessionDetails.clientSecret, expiresAt: sessionDetails.expiresAt,
            customer: sessionDetails.customer
          )
        } catch {
          Logger.integration.error("Error getting session details: \(error)")
          return nil
        }
      })
    }
  }

}
