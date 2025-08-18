import Foundation

internal class StripeAPI {
  private let baseURL = "https://api.stripe.com"
  private let baseCdnURL = "https://merchant-ui-api.stripe.com"
  private let apiVersion = "2025-07-30.basil"
  private let userAgent = "Stripe/v1 BillingSDKiOS/0.1.0"
  private let publishableKey: String
  private let httpClient: RetryingHTTPClient

  init(publishableKey: String) {
    self.publishableKey = publishableKey
    self.httpClient = RetryingHTTPClient()
  }

  private func handleResponse<T: Codable>(
    data: Data,
    response: URLResponse,
    expecting type: T.Type
  ) throws -> T {
    guard let httpResponse = response as? HTTPURLResponse else {
      throw StripeAPIError.networkError(URLError(.badServerResponse))
    }

    guard (200...299).contains(httpResponse.statusCode) else {
      throw StripeAPIError.from(statusCode: httpResponse.statusCode, data: data)
    }

    do {
      let decoder = JSONDecoder()
      decoder.dateDecodingStrategy = .secondsSince1970
      return try decoder.decode(type, from: data)
    } catch {
      throw StripeAPIError.decodingError(error)
    }
  }

  private func urlEncodedBody(_ items: [URLQueryItem]) -> Data? {
    var components = URLComponents()
    components.queryItems = items
    return components.percentEncodedQuery?.data(using: .utf8)
  }

  private func getEntitlements(
    ephemeralKey: String,
    forCustomerId customerId: String,
    limit: Int? = nil,
    startingAfter: String? = nil,
    endingBefore: String? = nil
  ) async throws -> StripeActiveEntitlementsListResponse {
    var urlComponents = URLComponents(string: "\(baseURL)/v1/entitlements/active_entitlements")!

    var queryItems: [URLQueryItem] = [URLQueryItem(name: "customer", value: customerId)]

    if let limit = limit { queryItems.append(URLQueryItem(name: "limit", value: String(limit))) }
    if let startingAfter = startingAfter {
      queryItems.append(URLQueryItem(name: "starting_after", value: startingAfter))
    }
    if let endingBefore = endingBefore {
      queryItems.append(URLQueryItem(name: "ending_before", value: endingBefore))
    }

    urlComponents.queryItems = queryItems

    guard let url = urlComponents.url else {
      throw StripeAPIError.invalidURL()
    }

    var request = URLRequest(url: url)
    request.setValue("Bearer \(ephemeralKey)", forHTTPHeaderField: "Authorization")
    request.setValue(apiVersion, forHTTPHeaderField: "Stripe-Version")
    request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

    do {
      let (data, response) = try await httpClient.data(for: request)
      return try handleResponse(
        data: data, response: response, expecting: StripeActiveEntitlementsListResponse.self)
    } catch let error as StripeAPIError {
      throw error
    } catch {
      throw StripeAPIError.networkError(error)
    }
  }

  func getAllEntitlements(ephemeralKey: String, forCustomerId customerId: String, limit: Int = 100)
    async throws -> [StripeActiveEntitlement]
  {
    var allEntitlements: [StripeActiveEntitlement] = []
    var startingAfter: String? = nil
    var hasMore = true

    while hasMore {
      let response = try await getEntitlements(
        ephemeralKey: ephemeralKey,
        forCustomerId: customerId,
        limit: limit,
        startingAfter: startingAfter
      )

      allEntitlements.append(contentsOf: response.data)
      hasMore = response.has_more

      if hasMore, let lastEntitlement = response.data.last {
        startingAfter = lastEntitlement.id
      }
    }

    return allEntitlements
  }

  func createCustomerPortalSession(ephemeralKey: String, customerId: String) async throws
    -> StripeCustomerPortalSession
  {
    guard let url = URL(string: "\(baseURL)/v1/billing_portal/sessions") else {
      throw StripeAPIError.invalidURL()
    }

    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("Bearer \(ephemeralKey)", forHTTPHeaderField: "Authorization")
    request.setValue(apiVersion, forHTTPHeaderField: "Stripe-Version")
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

    request.httpBody = urlEncodedBody([
      URLQueryItem(name: "customer", value: customerId)
    ])

    do {
      let (data, response) = try await httpClient.data(for: request)
      return try handleResponse(
        data: data, response: response, expecting: StripeCustomerPortalSession.self)
    } catch let error as StripeAPIError {
      throw error
    } catch {
      throw StripeAPIError.networkError(error)
    }
  }

  func fetchBuyButton(id: String) async throws -> StripeBuyButtonResponse {
    guard let url = URL(string: "\(baseCdnURL)/buy-button/\(id)") else {
      throw StripeAPIError.invalidURL()
    }

    var request = URLRequest(url: url)
    request.setValue("Bearer \(publishableKey)", forHTTPHeaderField: "Authorization")
    request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

    do {
      let (data, response) = try await httpClient.data(for: request)
      return try handleResponse(
        data: data, response: response, expecting: StripeBuyButtonResponse.self)
    } catch let error as StripeAPIError {
      throw error
    } catch {
      throw StripeAPIError.networkError(error)
    }
  }

  func claimCustomerSession(clientSecret: String, purpose: String) async throws
    -> StripeCustomerSessionClaimResponse
  {
    guard let url = URL(string: "\(baseURL)/v1/customer_sessions/claim") else {
      throw StripeAPIError.invalidURL()
    }

    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("Bearer \(publishableKey)", forHTTPHeaderField: "Authorization")
    request.setValue(apiVersion, forHTTPHeaderField: "Stripe-Version")
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

    request.httpBody = urlEncodedBody([
      URLQueryItem(name: "client_secret", value: clientSecret),
      URLQueryItem(name: "purpose", value: purpose),
    ])

    do {
      let (data, response) = try await httpClient.data(for: request)
      return try handleResponse(
        data: data, response: response, expecting: StripeCustomerSessionClaimResponse.self
      )
    } catch let error as StripeAPIError {
      throw error
    } catch {
      throw StripeAPIError.networkError(error)
    }
  }
}
