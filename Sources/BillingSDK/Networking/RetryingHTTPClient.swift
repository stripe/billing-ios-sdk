import Foundation

internal struct RetryingHTTPClient {
  private let session: URLSession
  private let maxRetryAttempts: Int = 2

  init(session: URLSession = .shared) {
    self.session = session
  }

  func data(for request: URLRequest) async throws -> (Data, URLResponse) {
    var attempt = 0

    while true {
      do {
        let (data, response) = try await session.data(for: request)

        if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 429,
          attempt < maxRetryAttempts
        {
          let sleepNs =
            retryAfterNanoseconds(from: httpResponse)
            ?? backoffDelayNanoseconds(forAttempt: attempt + 1)
          try? await Task.sleep(nanoseconds: sleepNs)
          attempt += 1
          continue
        }

        return (data, response)
      } catch {
        if attempt < maxRetryAttempts, isRetryableNetworkError(error) {
          let sleepNs = backoffDelayNanoseconds(forAttempt: attempt + 1)
          try? await Task.sleep(nanoseconds: sleepNs)
          attempt += 1
          continue
        }
        throw error
      }
    }
  }

  private func backoffDelayNanoseconds(forAttempt attempt: Int) -> UInt64 {
    let baseSeconds: Double = 0.5
    let delaySeconds = pow(2.0, Double(attempt - 1)) * baseSeconds
    return UInt64(delaySeconds * 1_000_000_000)
  }

  private func retryAfterNanoseconds(from response: HTTPURLResponse) -> UInt64? {
    let headerValue: String? = {
      if let value = response.value(forHTTPHeaderField: "Retry-After"), !value.isEmpty {
        return value
      }
      for (key, value) in response.allHeaderFields {
        if let keyString = key as? String, keyString.lowercased() == "retry-after",
          let valueString = value as? String, !valueString.isEmpty
        {
          return valueString
        }
      }
      return nil
    }()

    guard let raw = headerValue else { return nil }

    if let seconds = TimeInterval(raw.trimmingCharacters(in: .whitespacesAndNewlines)) {
      return UInt64(max(0, seconds) * 1_000_000_000)
    }

    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
    if let date = formatter.date(from: raw) {
      let seconds = max(0, date.timeIntervalSinceNow)
      return UInt64(seconds * 1_000_000_000)
    }

    return nil
  }

  private func isRetryableNetworkError(_ error: Error) -> Bool {
    guard let urlError = error as? URLError else { return false }
    switch urlError.code {
    case .timedOut,
      .cannotConnectToHost,
      .networkConnectionLost,
      .dnsLookupFailed,
      .notConnectedToInternet,
      .cannotFindHost,
      .internationalRoamingOff,
      .callIsActive,
      .dataNotAllowed,
      .secureConnectionFailed,
      .cannotLoadFromNetwork:
      return true
    default:
      return false
    }
  }
}
