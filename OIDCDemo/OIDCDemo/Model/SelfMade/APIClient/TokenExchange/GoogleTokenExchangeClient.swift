//
//  GoogleTokenExchangeClient.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/11/29.
//

import Foundation

/// 認可コードをトークンに交換し、応答の形として適正かどうかを確認しGoogleTokenResponseに変換して返す。
nonisolated struct GoogleTokenExchangeClient: GoogleTokenExchangeClientProtocol {

  func fetchTokens(code: Secret, codeVerifier: Secret, redirectURI: String, tokenEndpoint: URL) async throws -> GoogleTokenResponse {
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
