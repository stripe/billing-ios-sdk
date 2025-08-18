import Foundation

public struct UBCustomerSessionDetails: Codable {
  public let customer: String

  public let clientSecret: String

  public let expiresAt: Date
}

public struct UBErrorResponse: Codable {
  public let error: UBError
}

public struct UBError: Codable {
  public let type: String
  public let message: String?
}
