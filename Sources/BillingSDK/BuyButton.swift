import Foundation
import SwiftUI

#if canImport(UIKit)
  import UIKit
#endif

#if canImport(AppKit)
  import AppKit
#endif

/// An embeddable Buy Button with checkout configuration.
public struct BuyButton: Codable {
  public let id: String

  public let active: Bool

  public let checkoutUrl: String

  public let brandingSettings: BrandingConfiguration

  public let layout: Layout

  public let locale: String

  public let submitType: SubmitType

  public let lineItemGroup: LineItemGroup

  public let callToAction: String?

  public let ephemeralKeyProvider: EphemeralKeyProvider?
  public typealias EphemeralKeyProvider = () async throws -> String?

  public init(
    id: String, active: Bool, checkoutUrl: String, brandingSettings: BrandingConfiguration,
    layout: Layout, locale: String, lineItemGroup: LineItemGroup, submitType: SubmitType,
    callToAction: String?, ephemeralKeyProvider: EphemeralKeyProvider?
  ) {
    self.id = id
    self.active = active
    self.checkoutUrl = checkoutUrl
    self.brandingSettings = brandingSettings
    self.layout = layout
    self.locale = locale
    self.lineItemGroup = lineItemGroup
    self.submitType = submitType
    self.callToAction = callToAction
    self.ephemeralKeyProvider = ephemeralKeyProvider
  }

  private enum CodingKeys: String, CodingKey {
    case id
    case active
    case checkoutUrl
    case brandingSettings
    case layout
    case locale
    case submitType
    case lineItemGroup
    case callToAction
    // ephemeralKeyProvider intentionally not encoded
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    self.id = try container.decode(String.self, forKey: .id)
    self.active = try container.decode(Bool.self, forKey: .active)
    self.checkoutUrl = try container.decode(String.self, forKey: .checkoutUrl)
    self.brandingSettings = try container.decode(
      BrandingConfiguration.self, forKey: .brandingSettings)
    self.layout = try container.decode(Layout.self, forKey: .layout)
    self.locale = try container.decode(String.self, forKey: .locale)
    self.submitType = try container.decode(SubmitType.self, forKey: .submitType)
    self.lineItemGroup = try container.decode(LineItemGroup.self, forKey: .lineItemGroup)
    self.callToAction = try container.decodeIfPresent(String.self, forKey: .callToAction)
    self.ephemeralKeyProvider = nil
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(active, forKey: .active)
    try container.encode(checkoutUrl, forKey: .checkoutUrl)
    try container.encode(brandingSettings, forKey: .brandingSettings)
    try container.encode(layout, forKey: .layout)
    try container.encode(locale, forKey: .locale)
    try container.encode(submitType, forKey: .submitType)
    try container.encode(lineItemGroup, forKey: .lineItemGroup)
    try container.encodeIfPresent(callToAction, forKey: .callToAction)
  }

  public func handleBuyButtonClick() {
    Task {
      var urlComponents = URLComponents(string: checkoutUrl)

      if let ephemeralKeyProvider = ephemeralKeyProvider {
        if let ephemeralKey = try await ephemeralKeyProvider() {
          urlComponents?.queryItems = [URLQueryItem(name: "__ephemeral_key", value: ephemeralKey)]
        }
      }

      guard let url = urlComponents?.url else {
        return
      }

      await MainActor.run {
        #if canImport(UIKit) && !os(macOS)
          UIApplication.shared.open(url)
        #elseif canImport(AppKit)
          NSWorkspace.shared.open(url)
        #endif
      }
    }
  }

  public enum Layout: String, Codable {
    case button
    case card
  }

  public enum SubmitType: String, Codable {
    case buy
    case book
    case donate
    case subscribe
    case startTrial = "start_trial"
  }
}

public struct BrandingConfiguration: Codable {
  /// The background color of the checkout page.
  public let backgroundColor: String
  /// The color of the primary button.
  public let buttonColor: String
  /// The border style of the button.
  public let borderStyle: String
  /// The font family used.
  public let fontFamily: String?

  public init(
    backgroundColor: String, buttonColor: String, borderStyle: String, fontFamily: String?
  ) {
    self.backgroundColor = backgroundColor
    self.buttonColor = buttonColor
    self.borderStyle = borderStyle
    self.fontFamily = fontFamily
  }
}

public struct LineItemGroup: Codable {
  public let amount_total: String
  public let currency: String
  public let lineItems: [LineItem]
  public let trialPeriodDays: Int?
}

public struct LineItem: Codable {
  public let price: Price
}

public struct Price: Codable {
  public let product: Product
  public let recurring: Recurring
}

public struct Recurring: Codable {
  public let interval: String
  public let interval_count: Int
}

public struct Product: Codable {
  public let name: String
}

private struct BuyButtonEntry: Codable {
  public let buyButton: BuyButton
  public let retrievedAt: Date

  public init(buyButton: BuyButton, retrievedAt: Date) {
    self.buyButton = buyButton
    self.retrievedAt = retrievedAt
  }
}

private struct BuyButtonConstants {
  static let maximumStaleDuration: TimeInterval = 60 * 10
}

public final class BuyButtonManager {
  private var buyButtonEntries: [String: BuyButtonEntry]
  private let buyButtonLoader: BuyButtonLoader
  private let cache: KeyValueCache
  private let defaultEphemeralKeyProvider: BuyButton.EphemeralKeyProvider?

  public typealias BuyButtonLoader = (_: String) async throws -> BuyButton

  public convenience init(buyButtonLoader: @escaping BuyButtonLoader) {
    self.init(
      buyButtonLoader: buyButtonLoader, cache: UserDefaultsCache(), ephemeralKeyProvider: nil)
  }

  public init(
    buyButtonLoader: @escaping BuyButtonLoader,
    cache: KeyValueCache,
    ephemeralKeyProvider: BuyButton.EphemeralKeyProvider?
  ) {
    self.cache = cache
    self.defaultEphemeralKeyProvider = ephemeralKeyProvider
    if let cached: CacheEnvelope<[String: BuyButtonEntry]> =
      cache.loadCodable(forKey: LocalCacheKeys.buyButtons, as: [String: BuyButtonEntry].self)
    {
      self.buyButtonEntries = cached.value
    } else {
      self.buyButtonEntries = [:]
    }
    self.buyButtonLoader = buyButtonLoader
  }

  public func clearCaches() {
    cache.clear(forKey: LocalCacheKeys.buyButtons)
    buyButtonEntries.removeAll()
  }

  public func getBuyButton(id: String) async throws -> BuyButton {
    if let entry = buyButtonEntries[id],
      Date().timeIntervalSince(entry.retrievedAt) < BuyButtonConstants.maximumStaleDuration
    {
      return attachProvider(to: entry.buyButton)
    }

    do {
      let buyButton = try await buyButtonLoader(id)
      buyButtonEntries[id] = BuyButtonEntry(buyButton: buyButton, retrievedAt: Date())
      cache.saveCodable(buyButtonEntries, forKey: LocalCacheKeys.buyButtons, now: Date())
      return attachProvider(to: buyButton)
    } catch {
      if let entry = buyButtonEntries[id] {
        return attachProvider(to: entry.buyButton)
      }
      throw error
    }
  }

  private func attachProvider(to button: BuyButton) -> BuyButton {
    if button.ephemeralKeyProvider != nil { return button }
    return BuyButton(
      id: button.id,
      active: button.active,
      checkoutUrl: button.checkoutUrl,
      brandingSettings: button.brandingSettings,
      layout: button.layout,
      locale: button.locale,
      lineItemGroup: button.lineItemGroup,
      submitType: button.submitType,
      callToAction: button.callToAction,
      ephemeralKeyProvider: defaultEphemeralKeyProvider
    )
  }
}

extension BuyButton {
  /// Returns a SwiftUI view that handles checkout on tap.
  public func view() -> some View {
    BuyButtonView(
      buyButton: self,
      action: {
        self.handleBuyButtonClick()
      })
  }

  /// Returns a SwiftUI view with a custom action.
  public func view(action: @escaping () -> Void) -> some View {
    BuyButtonView(buyButton: self, action: action)
  }
}

public struct BuyButtonView: View {
  let buyButton: BuyButton
  let action: () -> Void

  public init(buyButton: BuyButton, action: @escaping () -> Void) {
    self.buyButton = buyButton
    self.action = action
  }

  public var body: some View {
    Group {
      switch buyButton.layout {
      case .button:
        buttonLayout
      case .card:
        if hasCompleteCardInformation {
          cardLayout
        } else {
          buttonLayout
        }
      }
    }
    .opacity(buyButton.active ? 1.0 : 0.6)
    .disabled(!buyButton.active)
  }

  private var buttonLayout: some View {
    Button(action: action) {
      Text(displayText)
        .font(.headline)
        .fontWeight(.semibold)
        .foregroundColor(textColor)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(minWidth: 120)
    }
    .background(backgroundColor)
    .cornerRadius(cornerRadius)
    .overlay(
      RoundedRectangle(cornerRadius: cornerRadius)
        .stroke(borderColor, lineWidth: borderWidth)
    )
  }

  private var cardLayout: some View {
    VStack(spacing: 24) {
      Text(productTitle)
        .font(.title)
        .fontWeight(.medium)
        .foregroundColor(.white)

      HStack(alignment: .center, spacing: 12) {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
          Text(currencySymbol)
            .font(.system(size: 36, weight: .medium, design: .default))
            .foregroundColor(.white)

          Text(priceAmount)
            .font(.system(size: 48, weight: .medium, design: .default))
            .foregroundColor(.white)
        }

        VStack(alignment: .leading, spacing: 0) {
          Text("per")
            .font(.body)
            .fontWeight(.medium)
            .foregroundColor(.white)
          Text(priceInterval)
            .font(.body)
            .fontWeight(.medium)
            .foregroundColor(.white)
        }
      }
      .padding(.bottom, 8)

      Button(action: action) {
        Text(displayText)
          .font(.headline)
          .fontWeight(.semibold)
          .foregroundColor(.white)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 16)
          .background(backgroundColor)
          .cornerRadius(8)
          .overlay(
            RoundedRectangle(cornerRadius: 8)
              .stroke(borderColor, lineWidth: borderWidth)
          )
      }
    }
    .padding(.horizontal, 32)
    .padding(.vertical, 40)
    .background(
      LinearGradient(
        gradient: Gradient(colors: [
          Color(red: 0.4, green: 0.45, blue: 0.65),
          Color(red: 0.35, green: 0.4, blue: 0.6),
        ]),
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )
    )
    .cornerRadius(16)
    .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
  }

  private var displayText: String {
    if let customCallToAction = buyButton.callToAction {
      return customCallToAction
    }

    switch buyButton.submitType {
    case .buy:
      return "Buy now"
    case .book:
      return "Book now"
    case .donate:
      return "Donate"
    case .subscribe:
      return "Subscribe"
    case .startTrial:
      return "Start trial"
    }
  }

  private var hasCompleteCardInformation: Bool {
    guard let firstLineItem = buyButton.lineItemGroup.lineItems.first,
      !firstLineItem.price.product.name.isEmpty,
      Int(buyButton.lineItemGroup.amount_total) != nil,
      !firstLineItem.price.recurring.interval.isEmpty
    else {
      return false
    }
    return true
  }

  private var productTitle: String {
    return buyButton.lineItemGroup.lineItems.first?.price.product.name ?? ""
  }

  private var priceAmount: String {
    guard let amountMinorUnits = Int(buyButton.lineItemGroup.amount_total) else {
      return ""
    }

    let currency = buyButton.lineItemGroup.currency.lowercased()
    let divisor = currencyDivisor(for: currency)

    if divisor == 1 {
      // Zero decimal currencies (like JPY, KRW)
      return "\(amountMinorUnits)"
    } else {
      let majorUnits = Double(amountMinorUnits) / Double(divisor)

      if majorUnits.truncatingRemainder(dividingBy: 1) == 0 {
        return String(format: "%.0f", majorUnits)
      } else {
        return String(format: "%.2f", majorUnits)
      }
    }
  }

  private func currencyDivisor(for currency: String) -> Int {
    switch currency.lowercased() {
    case "jpy", "krw", "pyg", "rwf", "ugx", "vnd", "vuv", "xaf", "xof", "xpf":
      return 1
    case "bhd", "jod", "kwd", "omr", "tnd":
      return 1000
    default:
      return 100
    }
  }

  private var priceInterval: String {
    guard let firstLineItem = buyButton.lineItemGroup.lineItems.first else {
      return ""
    }

    let interval = firstLineItem.price.recurring.interval
    let count = firstLineItem.price.recurring.interval_count

    if count == 1 {
      return interval
    } else {
      return "\(count) \(interval)s"
    }
  }

  private var currencySymbol: String {
    let currency = buyButton.lineItemGroup.currency.lowercased()

    switch currency {
    case "usd":
      return "$"
    case "eur":
      return "€"
    case "gbp":
      return "£"
    case "jpy":
      return "¥"
    case "cad":
      return "C$"
    case "aud":
      return "A$"
    case "chf":
      return "CHF"
    case "cny":
      return "¥"
    case "sek":
      return "kr"
    case "nok":
      return "kr"
    case "dkk":
      return "kr"
    case "pln":
      return "zł"
    case "czk":
      return "Kč"
    case "huf":
      return "Ft"
    case "inr":
      return "₹"
    case "krw":
      return "₩"
    case "brl":
      return "R$"
    case "mxn":
      return "$"
    case "sgd":
      return "S$"
    case "hkd":
      return "HK$"
    case "nzd":
      return "NZ$"
    case "zar":
      return "R"
    case "try":
      return "₺"
    case "rub":
      return "₽"
    default:
      return currency.uppercased()
    }
  }

  private var backgroundColor: Color {
    Color(hex: buyButton.brandingSettings.buttonColor) ?? .blue
  }

  private var textColor: Color {
    let bgColor = Color(hex: buyButton.brandingSettings.buttonColor) ?? .blue
    return isLightColor(bgColor) ? .black : .white
  }

  private var borderColor: Color {
    switch buyButton.brandingSettings.borderStyle.lowercased() {
    case "none":
      return .clear
    case "solid":
      return backgroundColor.opacity(0.8)
    default:
      return .gray.opacity(0.3)
    }
  }

  private var borderWidth: CGFloat {
    switch buyButton.brandingSettings.borderStyle.lowercased() {
    case "none":
      return 0
    default:
      return 1
    }
  }

  private var cornerRadius: CGFloat {
    switch buyButton.layout {
    case .button:
      return 8
    case .card:
      return 8
    }
  }

  private func isLightColor(_ color: Color) -> Bool {
    if color == .white || color == .yellow || color == .cyan || color == .green {
      return true
    }
    return false
  }
}

extension Color {
  fileprivate init?(hex: String) {
    var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
    hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

    var rgb: UInt64 = 0

    guard Scanner(string: hexSanitized).scanHexInt64(&rgb) else {
      return nil
    }

    let length = hexSanitized.count

    if length == 6 {
      self.init(
        red: Double((rgb & 0xFF0000) >> 16) / 255.0,
        green: Double((rgb & 0x00FF00) >> 8) / 255.0,
        blue: Double(rgb & 0x0000FF) / 255.0
      )
    } else if length == 8 {
      self.init(
        red: Double((rgb & 0xFF00_0000) >> 24) / 255.0,
        green: Double((rgb & 0x00FF_0000) >> 16) / 255.0,
        blue: Double((rgb & 0x0000_FF00) >> 8) / 255.0,
        opacity: Double(rgb & 0x0000_00FF) / 255.0
      )
    } else {
      return nil
    }
  }
}
