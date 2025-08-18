import Foundation

public enum BillingSDKError: Error, LocalizedError {
  case unauthenticated
  case invalidState(message: String)
  case network(underlying: Error?)
  case decoding(underlying: Error?)
  case rateLimited
  case server(statusCode: Int)
  case stripe(message: String, statusCode: Int?)

  public var errorDescription: String? {
    switch self {
    case .unauthenticated:
      return "Authentication required"
    case let .invalidState(message):
      return message
    case let .network(underlying):
      return underlying?.localizedDescription ?? "Network error"
    case let .decoding(underlying):
      return underlying?.localizedDescription ?? "Decoding error"
    case .rateLimited:
      return "Rate limit exceeded"
    case let .server(statusCode):
      return "Server error (HTTP \(statusCode))"
    case let .stripe(message, _):
      return message
    }
  }

  internal static func fromStripeAPIError(_ e: StripeAPIError) -> BillingSDKError {
    switch e.errorType {
    case .authenticationError:
      return .unauthenticated
    case .rateLimitError:
      return .rateLimited
    case .serverError:
      return .server(statusCode: e.statusCode ?? 500)
    case .networkError:
      return .network(underlying: e.underlyingError)
    case .validationError:
      return .decoding(underlying: e.underlyingError)
    case .clientError, .unknownError:
      return .stripe(message: e.errorDescription ?? "Stripe error", statusCode: e.statusCode)
    }
  }
}
