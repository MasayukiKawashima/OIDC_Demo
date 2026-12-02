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
  private let tokenExchangeClient: any GoogleTokenExchangeClientProtocol
  // ブラウザで Safari と Cookie を共有しない（エフェメラル）かどうか
  private let prefersEphemeral: Bool

  // MARK: - Init

  init(discoveryClient: any GoogleDiscoveryClientProtocol = GoogleDiscoveryClient(),
       tokenExchangeClient: any GoogleTokenExchangeClientProtocol = GoogleTokenExchangeClient(),
       prefersEphemeral: Bool) {
    self.discoveryClient = discoveryClient
    self.tokenExchangeClient = tokenExchangeClient
    self.prefersEphemeral = prefersEphemeral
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
    // 認可リクエストを行うための環境構築
    let authorizationSession = GoogleAuthorizationSession(authorizationEndpoint: googleEndpoints.authorizationEndpoint,
                                                          redirectURI: redirectURI,
                                                          state: state,
                                                          nonce: nonce,
                                                          codeChallenge: pkce.challenge,
                                                          codeChallengeMethod: pkce.method,
                                                          prefersEphemeral: prefersEphemeral)

    // 認可リクエスト開始。ブラウザでサインイン・同意してもらい、認可コードを受け取る
    let authorizationCode: Secret = try await authorizationSession.start()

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
