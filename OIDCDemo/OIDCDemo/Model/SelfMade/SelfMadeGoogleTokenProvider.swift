//
//  SelfMadeGoogleTokenProvider.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/11/20.
//

import Foundation


// 自前実装の認可、認証処理
struct SelfMadeGoogleTokenProvider: GoogleTokenProvider {

  // MARK: - Properties

  private let discoveryClient: any GoogleDiscoveryClientProtocol
  private let authorizationClient: any GoogleAuthorizationClientProtocol
  private let tokenExchangeClient: any GoogleTokenExchangeClientProtocol

  // MARK: - Init

  init(discoveryClient: any GoogleDiscoveryClientProtocol = GoogleDiscoveryClient(),
       authorizationClient: any GoogleAuthorizationClientProtocol = GoogleAuthorizationClient(),
       tokenExchangeClient: any GoogleTokenExchangeClientProtocol = GoogleTokenExchangeClient()) {
    self.discoveryClient = discoveryClient
    self.authorizationClient = authorizationClient
    self.tokenExchangeClient = tokenExchangeClient
  }

  // MARK: - fetchVerifiedTokens

  func fetchVerifiedTokens() async throws -> GoogleTokens {

    // ディスカバリへのリクエスト。各種エンドポイントを取得。
    let googleEndpoints = try await discoveryClient.fetchEndpoints()

    // stateとnonceの作成
    let state = try SecureRandom.base64URLString(byteCount: 32)
    let nonce = try SecureRandom.base64URLString(byteCount: 32)
    // PKCEの構成
    let pkce: PKCE = try PKCE()

    // リダイレクト URI。認可リクエストとトークン交換で使用
    let redirectURI = "\(AppConfig.googleReversedClientID):/oauth2redirect"

    // 認可リクエストの作成
    let authorizationRequest = GoogleAuthorizationRequest(authorizationEndpoint: googleEndpoints.authorizationEndpoint,
                                                          redirectURI: redirectURI,
                                                          state: state,
                                                          nonce: nonce,
                                                          codeChallenge: pkce.challenge,
                                                          codeChallengeMethod: pkce.method)

    // 認可リクエスト。ブラウザでサインイン・同意してもらい、認可コードを受け取る
    let authorizationCode: Secret = try await authorizationClient.authorize(authorizationRequest)

    // トークン引き換え
    let googleTokenResponse = try await tokenExchangeClient.fetchTokens(code: authorizationCode,
                                                                        codeVerifier: pkce.verifier,
                                                                        redirectURI: redirectURI,
                                                                        tokenEndpoint: googleEndpoints.tokenEndpoint)

    // IDトークンの確認
    let idTokenValidator = IDTokenValidator(expectedAudience: AppConfig.googleClientID)
    try idTokenValidator.validate(googleTokenResponse.idToken, expectedNonce: nonce)

    // GoogleTokensへの変換し、返す
    print("[SelfMade] fetchVerifiedTokens: 成功")
    return GoogleTokens(idToken: googleTokenResponse.idToken, accessToken: googleTokenResponse.accessToken)
  }
}
