import Foundation

internal enum StripeErrorType {
  case clientError
  case serverError
  case networkError
  case validationError
  case authenticationError
  case rateLimitError
  case unknownError
}

internal struct StripeAPIError: LocalizedError {
  internal let stripeError: StripeError?
  internal let errorType: StripeErrorType
  internal let statusCode: Int?
  internal let underlyingError: Error?

  internal init(
    stripeError: StripeError?,
    errorType: StripeErrorType,
    statusCode: Int? = nil,
    underlyingError: Error? = nil
  ) {
    self.stripeError = stripeError
    self.errorType = errorType
    self.statusCode = statusCode
    self.underlyingError = underlyingError
  }

  internal var errorDescription: String? {
    if let stripeError = stripeError {
      return "Stripe API Error: \(stripeError.message)"
    }

    switch errorType {
    case .clientError:
      if let statusCode = statusCode {
        return "Client error (HTTP \(statusCode))"
      }
      return "Client error"
    case .serverError:
      if let statusCode = statusCode {
        return "Server error (HTTP \(statusCode))"
      }
      return "Server error"
    case .networkError:
      if let underlyingError = underlyingError {
        return "Network error: \(underlyingError.localizedDescription)"
      }
      return "Network error"
    case .validationError:
      return "Request validation error"
    case .authenticationError:
      return "Authentication error"
    case .rateLimitError:
      return "Rate limit exceeded"
    case .unknownError:
      return "Unknown error occurred"
    }
  }

  internal static func from(statusCode: Int, data: Data) -> StripeAPIError {
    let stripeError = try? JSONDecoder().decode(StripeErrorResponse.self, from: data).error

    let errorType: StripeErrorType
    switch statusCode {
    case 400, 404, 409, 422:
      errorType = .clientError
    case 401, 403:
      errorType = .authenticationError
    case 429:
      errorType = .rateLimitError
    case 500...599:
      errorType = .serverError
    default:
      errorType = .unknownError
    }

    return StripeAPIError(
      stripeError: stripeError,
      errorType: errorType,
      statusCode: statusCode
    )
  }

  internal static func networkError(_ error: Error) -> StripeAPIError {
    return StripeAPIError(
      stripeError: nil,
      errorType: .networkError,
      underlyingError: error
    )
  }

  internal static func decodingError(_ error: Error) -> StripeAPIError {
    return StripeAPIError(
      stripeError: nil,
      errorType: .validationError,
      underlyingError: error
    )
  }

  internal static func invalidURL() -> StripeAPIError {
    return StripeAPIError(
      stripeError: nil,
      errorType: .clientError
    )
  }
}
