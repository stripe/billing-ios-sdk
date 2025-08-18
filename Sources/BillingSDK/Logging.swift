import OSLog

extension Logger {
  private static var subsystem = "com.stripe.billing-sdk"

  static let integration = Logger(subsystem: subsystem, category: "integration")

  static let lifecycle = Logger(subsystem: subsystem, category: "lifecycle")
}
