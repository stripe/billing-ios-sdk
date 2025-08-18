import Foundation
import XCTest

@testable import BillingSDK

private class StubURLProtocol: URLProtocol {
  // Sequence of results to return for subsequent requests
  static var responses: [Result<(HTTPURLResponse, Data), Error>] = []

  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    guard !StubURLProtocol.responses.isEmpty else {
      // Default to 200 OK if nothing specified
      let response = HTTPURLResponse(
        url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: Data())
      client?.urlProtocolDidFinishLoading(self)
      return
    }

    let result = StubURLProtocol.responses.removeFirst()
    switch result {
    case let .success((response, data)):
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: data)
      client?.urlProtocolDidFinishLoading(self)
    case let .failure(error):
      client?.urlProtocol(self, didFailWithError: error)
    }
  }

  override func stopLoading() {}
}

final class RetryingHTTPClientTests: XCTestCase {
  private func makeSession() -> URLSession {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [StubURLProtocol.self]
    return URLSession(configuration: config)
  }

  func testRetriesOnNetworkErrorThenSucceeds() async throws {
    let session = makeSession()
    let client = RetryingHTTPClient(session: session)

    let url = URL(string: "https://example.com/test")!
    var request = URLRequest(url: url)
    request.httpMethod = "GET"

    // Simulate: first attempt network error, second attempt 200 OK
    StubURLProtocol.responses = [
      .failure(URLError(.timedOut)),
      .success(
        (
          HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!,
          Data("ok".utf8)
        )),
    ]

    let (data, response) = try await client.data(for: request)
    let http = response as! HTTPURLResponse
    XCTAssertEqual(http.statusCode, 200)
    XCTAssertEqual(String(data: data, encoding: .utf8), "ok")
  }

  func testRetriesOn429WithRetryAfterSeconds() async throws {
    let session = makeSession()
    let client = RetryingHTTPClient(session: session)

    let url = URL(string: "https://example.com/rate")!
    var request = URLRequest(url: url)

    let headers = ["Retry-After": "0"]
    let rateLimited = HTTPURLResponse(
      url: url, statusCode: 429, httpVersion: nil, headerFields: headers)!
    let ok = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!

    StubURLProtocol.responses = [
      .success((rateLimited, Data())),
      .success((ok, Data("done".utf8))),
    ]

    let (data, response) = try await client.data(for: request)
    let http = response as! HTTPURLResponse
    XCTAssertEqual(http.statusCode, 200)
    XCTAssertEqual(String(data: data, encoding: .utf8), "done")
  }

  func testStopsAfterMaxRetries() async {
    let session = makeSession()
    let client = RetryingHTTPClient(session: session)

    let url = URL(string: "https://example.com/fail")!
    let request = URLRequest(url: url)

    // Exceed max retries (2) => 3 consecutive transient errors -> throw
    StubURLProtocol.responses = [
      .failure(URLError(.networkConnectionLost)),
      .failure(URLError(.notConnectedToInternet)),
      .failure(URLError(.timedOut)),
    ]

    do {
      _ = try await client.data(for: request)
      XCTFail("Expected error after exceeding retries")
    } catch {
      // ok
    }
  }
}
