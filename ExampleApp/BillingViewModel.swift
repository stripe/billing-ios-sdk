import BillingSDK
import Foundation
import SwiftUI

#if canImport(UIKit)
  import UIKit
#endif

@MainActor
class BillingViewModel: ObservableObject {
  @Published var buyButtons: [BuyButton] = []
  @Published var entitlements: [Entitlement] = []
  @Published var hasPremiumAccess: Bool?
  @Published var alertMessage = ""
  @Published var hasSessionPresent = true
  @Published var entitlementsReady = false
  @Published var isLoadingBuyButtons = false
  @Published var isLoadingEntitlements = false
  @Published var isLoadingCustomerPortal = false

  private let billingSDK: BillingSDK

  init() {
    let configuration = BillingSDK.Configuration(
      publishableKey: Constant.stripePublishableKey,
      maximumStaleEntitlementsDuration: TimeInterval(60 * 5)
    )
    billingSDK = BillingSDK(configuration: configuration)

    billingSDK.setCustomerSessionProvider { [weak self] in
      return try await self?.getCustomerSession()
    }

    billingSDK.onEntitlementsChanged({ [weak self] _ in
      Task {
        await self?.loadEntitlements(forceRefresh: false)
      }
    })

    Task {
      await loadBuyButtons()
      await loadEntitlements(forceRefresh: true)
    }
  }

  // MARK: - UI Interaction
  func handleLoginToggle() async {
    await loadEntitlements(forceRefresh: true)
  }

  // MARK: - Customer Session Management

  private func getCustomerSession() async throws -> UBCustomerSessionDetails? {
    guard let url = URL(string: "\(Constant.backendUrl)/authenticate") else {
      showAlert("Invalid backend url \(Constant.backendUrl)/authenticate")
      return nil
    }

    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")

    struct RequestBody: Codable {
      let customerId: String
      let hasSessionPresent: Bool
    }

    let requestBody = RequestBody(
      customerId: Constant.stripeCustomerId,
      hasSessionPresent: self.hasSessionPresent
    )

    do {
      request.httpBody = try JSONEncoder().encode(requestBody)
    } catch {
      throw NSError(
        domain: "BillingViewModelError", code: 1,
        userInfo: [NSLocalizedDescriptionKey: "Failed to encode request body: \(error.localizedDescription)"]
      )
    }

    let (data, response) = try await URLSession.shared.data(for: request)

    guard let httpResponse = response as? HTTPURLResponse else {
      showAlert("Invalid response while fetching from \(Constant.backendUrl)/authenticate")
      return nil
    }

    switch httpResponse.statusCode {
    case 200:
      // Success - decode the response
      do {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        let sessionDetails = try decoder.decode(UBCustomerSessionDetails.self, from: data)
        self.hasSessionPresent = true
        return sessionDetails
      } catch {
        throw NSError(
          domain: "BillingViewModelError", code: 4,
          userInfo: [
            NSLocalizedDescriptionKey: "Failed to decode response: \(error.localizedDescription)"
          ])
      }
    case 401:
      return nil
    default:
      let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
      showAlert(
        "Received unexpected status code from \(Constant.backendUrl)/authenticate: \(httpResponse.statusCode): \(errorMessage)"
      )
      return nil
    }
  }

  // MARK: - Buy Buttons

  private func loadBuyButtons() async {
    isLoadingBuyButtons = true
    defer { isLoadingBuyButtons = false }

    do {
      let buyButton = try await billingSDK.getBuyButton(id: Constant.stripeBuyButtonId)
      self.buyButtons = [buyButton]
    } catch {
      showAlert("Failed to fetch buy buttons: \(error.localizedDescription)")
    }
  }

  // MARK: - Entitlements

  func loadEntitlements(forceRefresh: Bool) async {
    isLoadingEntitlements = true
    defer { isLoadingEntitlements = false }

    do {
      let entitlements = try await billingSDK.getActiveEntitlements(forceRefresh: forceRefresh)
      self.entitlements = entitlements
      let hasAccess = try await billingSDK.hasEntitlement(
        lookupKey: Constant.premiumFeatureLookupKey)
      self.hasPremiumAccess = hasAccess
      self.entitlementsReady = true
    } catch {
      showAlert("Failed to fetch entitlements: \(error.localizedDescription)")
    }
  }

  // MARK: - Customer Portal

  func openCustomerPortal() {
    guard hasSessionPresent else {
      showAlert("Please establish a session to access the customer portal")
      return
    }

    Task {
      isLoadingCustomerPortal = true
      defer { isLoadingCustomerPortal = false }

      do {
        guard let presentingViewController = getTopMostViewController() else {
          showAlert("Could not find presenting view controller")
          return
        }

        let portal = try await billingSDK.getCustomerPortal()
        portal.presentCustomerPortal(from: presentingViewController)
      } catch {
        showAlert("Failed to open customer portal: \(error.localizedDescription)")
      }
    }
  }

  // MARK: - Utility Methods

  private func getTopMostViewController() -> UIViewController? {
    guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
      let window = windowScene.windows.first,
      let rootViewController = window.rootViewController
    else {
      return nil
    }

    // Find the topmost presented view controller
    var presentingViewController = rootViewController
    while let presented = presentingViewController.presentedViewController {
      presentingViewController = presented
    }

    return presentingViewController
  }

  private func showAlert(_ message: String) {
    alertMessage = message
  }
}
