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
    let request: URLRequest = makeTokenRequest(code: code, codeVerifier: codeVerifier, redirectURI: redirectURI, tokenEndpoint: tokenEndpoint)
  }

  /// リクエスト組み立て
  private func makeTokenRequest(code: Secret, codeVerifier: Secret, redirectURI: String, tokenEndpoint: URL) -> URLRequest {
    var request = URLRequest(url: tokenEndpoint)
    request.httpMethod = "POST"

    // bodyの形式を指定
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

    // bodyの設定（application/x-www-form-urlencoded形式）
    let fields: [(name: String, value: String)] = [
      ("client_id", "\(AppConfig.googleClientID)"),
      ("code", "\(code.reveal())"),
      ("code_verifier", "\(codeVerifier.reveal())"),
      ("grant_type", "authorization_code"),
      ("redirect_uri", redirectURI)
    ]
    request.httpBody = FormURLEncoding.encode(fields)

    return request
  }

  // 平文のトークンを持つため、クライアントの外から使えないよう private にしている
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
}
