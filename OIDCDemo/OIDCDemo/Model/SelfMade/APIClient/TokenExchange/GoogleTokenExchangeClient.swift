//
//  GoogleTokenExchangeClient.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/11/29.
//

import Foundation

/// 認可コードをトークンに交換し、応答の形として適正かどうかを確認しGoogleTokenResponseに変換して返す。
nonisolated struct GoogleTokenExchangeClient: GoogleTokenExchangeClientProtocol {

  // MARK: - Properties

  private let session: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.urlCache = nil
    return URLSession(configuration: configuration)
  }()

  // MARK: - fetchTokens

  func fetchTokens(code: Secret, codeVerifier: Secret, redirectURI: String, tokenEndpoint: URL) async throws -> GoogleTokenResponse {

    // リクエスト組み立て
    let request: URLRequest = makeTokenRequest(code: code,
                                               codeVerifier: codeVerifier,
                                               redirectURI: redirectURI,
                                               tokenEndpoint: tokenEndpoint)

    // リクエスト開始
    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await session.data(for: request)
    } catch {
      print("[TokenExchange] 失敗（通信エラー：\(type(of: error))）")
      throw GoogleTokenExchangeError.network
    }

    // ステータス確認
    guard let http = response as? HTTPURLResponse else {
      throw GoogleTokenExchangeError.invalidResponse
    }
    switch http.statusCode {
    case 200:
      break
    default:
      if let errorBody = try? JSONDecoder().decode(TokenErrorResponseBody.self, from: data) {
        print("[TokenExchange] 失敗（\(http.statusCode) \(errorBody.error)）")
        throw GoogleTokenExchangeError.tokenRequestFailed(errorBody.error)
      }
      print("[TokenExchange] 失敗（\(http.statusCode)）")
      throw GoogleTokenExchangeError.unexpectedStatus(http.statusCode)
    }

    // TokenResponseBodyの確認のためにデコード
    let responseBody: TokenResponseBody
    do {
      responseBody = try JSONDecoder().decode(TokenResponseBody.self, from: data)
    } catch {
      print("[TokenExchange] 失敗（レスポンスを読めない）")
      throw GoogleTokenExchangeError.invalidResponse
    }

    // 確認
    try validateTokenResponseBody(target: responseBody)

    print("[TokenExchange] 成功")
    return GoogleTokenResponse(idToken: Secret(responseBody.idToken), accessToken: Secret(responseBody.accessToken))
  }

  // MARK: - HelperMethod

  /// リクエスト組み立て
  private func makeTokenRequest(code: Secret, codeVerifier: Secret, redirectURI: String, tokenEndpoint: URL) -> URLRequest {

    var request = URLRequest(url: tokenEndpoint)
    request.httpMethod = "POST"

    // bodyの形式を指定
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

    // bodyの設定（application/x-www-form-urlencoded形式）
    let fields: [(name: String, value: String)] = [
      ("client_id", AppConfig.googleClientID),
      ("code", code.reveal()),
      ("code_verifier", codeVerifier.reveal()),
      ("grant_type", "authorization_code"),
      ("redirect_uri", redirectURI),
    ]
    request.httpBody = FormURLEncoding.encode(fields)

    return request
  }

  /// TokenResponseBodyの内容の確認
  private func validateTokenResponseBody(target: TokenResponseBody) throws {

    guard target.tokenType.lowercased() == "bearer" else {
      print("[TokenExchange] 失敗（不正なtokenType）")
      throw GoogleTokenExchangeError.invalidResponse
    }

    guard !target.idToken.isEmpty else {
      print("[TokenExchange] 失敗（idTokenが空）")
      throw GoogleTokenExchangeError.invalidResponse
    }

    guard !target.accessToken.isEmpty else {
      print("[TokenExchange] 失敗（accessTokenが空）")
      throw GoogleTokenExchangeError.invalidResponse
    }

    print("[TokenExchange] TokenResponseBodyの確認: OK")
  }

  // MARK: - Private Struct

  /// 平文のトークンを持つため、クライアントの外から使えないよう private にしている
  private struct TokenResponseBody: Decodable {

    let idToken: String
    let accessToken: String
    let tokenType: String

    private enum CodingKeys: String, CodingKey {

      case accessToken = "access_token"
      case idToken = "id_token"
      case tokenType = "token_type"
    }
  }

  private struct TokenErrorResponseBody: Decodable {

    let error: String
  }
}
