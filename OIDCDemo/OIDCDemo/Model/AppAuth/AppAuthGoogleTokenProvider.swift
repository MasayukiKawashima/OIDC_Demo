//
//  AppAuthGoogleTokenProvider.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/04.
//

import Foundation
import AppAuth

/// AppAuth-iOS による認可、認証処理
struct AppAuthGoogleTokenProvider: GoogleTokenProvider {

  // MARK: - Properties

  private let expectedIssuer = "https://accounts.google.com"
  private let redirectURL: URL

  // MARK: - Init

  init() {

    guard let redirectURL = URL(string: "\(AppConfig.googleReversedClientID):/oauth2redirect") else {
      preconditionFailure("リダイレクトURIを組み立てられません。Config.xcconfig を確認してください")
    }
    self.redirectURL = redirectURL
  }

  // MARK: - fetchVerifiedTokens

  func fetchVerifiedTokens() async throws -> GoogleTokens {

    print("[AppAuth] fetchVerifiedTokens: 開始")

    // Discoveryとセッションし、確認済みのOIDServiceConfigurationを作成
    let configuration = try await fetchConfiguration()

    // 認可リクエストの組み立て
    let authorizationRequest = OIDAuthorizationRequest(configuration: configuration,
                                                       clientId: AppConfig.googleClientID,
                                                       scopes: [OIDScopeOpenID, OIDScopeProfile],
                                                       redirectURL: redirectURL,
                                                       responseType: OIDResponseTypeCode,
                                                       additionalParameters: nil)

    // リクエスト内の検証目的の要素が正しく生成できているかを確認
    // AppAuth は乱数の生成に失敗すると、エラーにせず state・nonce・code_verifier を nil のまま進める。
    // そのまま進むと、state の照合が 『両方 nil で一致』として通り、nonce の照合も行われないため、ここで止める
    guard authorizationRequest.state != nil,
          authorizationRequest.nonce != nil,
          authorizationRequest.codeVerifier != nil,
          authorizationRequest.codeChallenge != nil else {
      print("[Authorization] 失敗（state・nonce・PKCE を生成できない）")
      throw AppAuthGoogleTokenProviderError.authorizationRequestGenerationFailed
    }

    // 認可リクエスト
    let externalUserAgentSession = AppAuthExternalUserAgentSession(prefersEphemeral: true)
    let authorizationResponse: OIDAuthorizationResponse
    do {
      authorizationResponse = try await externalUserAgentSession.start(request: authorizationRequest)
    } catch let error as AppAuthExternalUserAgentSessionError {
      // AppAuthExternalUserAgentSession自身の失敗は変換せずにそのまま投げる
      throw error
    } catch {
      // AppAuthが投げてきたエラーを、キャンセルか失敗かに変換する
      // state は上の guard で nil でないことを確認済み
      throw convertAuthorizationError(error, expectedState: authorizationRequest.state!)
    }

    // レスポンスに認可コードが含まれているかを確認
    // AppAuth は戻りURLに code があるかを確かめないため、response があっても authorizationCode が nil のことがある
    // この現象は正規の Google の応答では起こらないが、仕様と違う応答や偽の戻りURLでは起こり得る
    // code がないまま tokenExchangeRequest() を呼ぶと、nil ではなく例外になりアプリが落ちるため、ここで止める
    guard authorizationResponse.authorizationCode != nil else {
      print("[Authorization] 失敗（認可コードがない）")
      throw AppAuthGoogleTokenProviderError.authorizationMissingCode
    }

    print("[Authorization] 成功")

    // トークンリクエストの組み立て
    // 認可コード、リダイレクトURI、client_id、code_verifier は、元の認可リクエストとレスポンスから AppAuth が詰める
    // AppAuth3.1.0 はtokenExchangeRequest() nil を返す経路を持たない（作れない場合は例外になる）が、宣言は nullable のため、
    // 将来の版で nil を返すようになった場合に備えて確かめる
    guard let tokenRequest = authorizationResponse.tokenExchangeRequest() else {
      print("[TokenExchange] 失敗（トークンリクエストを作成できない）")
      throw AppAuthGoogleTokenProviderError.tokenExchangeRequestGenerationFailed
    }

    let tokenResponse: OIDTokenResponse
    do {
      tokenResponse = try await performTokenRequest(tokenRequest,
                                                    originalAuthorizationResponse: authorizationResponse)
    } catch let error as AppAuthGoogleTokenProviderError {
      // アプリ側の失敗（レスポンスもエラーもない）は変換せずにそのまま投げる
      throw error
    } catch {
      throw convertTokenExchangeError(error)
    }

    // AppAuth が確かめない項目を、自前実装と同じ範囲で確認
    try validateTokenResponse(tokenResponse)

    print("[TokenExchange] 成功")
    // IDトークンの確認（iss・aud・exp・iat・nonce）は、AppAuth が perform の中で済ませている

    // GoogleTokensのリターン
    // idToken・accessToken は validateTokenResponse で nil・空でないことを確認済み
    print("[AppAuth] fetchVerifiedTokens: 成功")
    return GoogleTokens(idToken: Secret(tokenResponse.idToken!),
                        accessToken: Secret(tokenResponse.accessToken!))
  }

  // MARK: - Discovery

  /// Discovery を取得し、AppAuth が行わない確認（issuer と https）をしてから返す
  private func fetchConfiguration() async throws -> OIDServiceConfiguration {

    let issuerURL = URL(string: expectedIssuer)!

    // OIDServiceConfigurationとはIdPの各種エンドポイントがまとめられているクラス
    // 作成するにはOIDAuthorizationService.discoverConfiguration(forIssuer:)（Discoveryとのセッションメソッド）で作るか
    // 自身でエンドポイントのURLを一つずつ設定し初期化して作る
    let configuration: OIDServiceConfiguration
    do {
      // discoverConfiguration(forIssuer:) は次の処理を内部で行う
      // URLの組み立て（issuer に /.well-known/openid-configuration を付ける）、
      // GET の通信（AppAuthNetworkConfiguration で設定した URLSession を使う）、
      // 通信エラーとステータスコードの確認、JSON の読み込みと必須の項目の確認、
      // OIDServiceConfiguration の作成と返却
      configuration = try await OIDAuthorizationService.discoverConfiguration(forIssuer: issuerURL)
    } catch {
      // AppAuth の NSError は userInfo を含むため、ドメインとコードだけを取り出す
      let nsError = error as NSError
      print("[Discovery] 失敗（\(nsError.domain)：\(nsError.code)）")
      throw AppAuthGoogleTokenProviderError.discoveryFailed(domain: nsError.domain, code: nsError.code)
    }

    // issuerとhttpsの確認はAppAuthはやらないのでアプリ側で確認
    // issuer の一致は仕様上の必須（OpenID Connect Discovery 1.0 の 4.3、RFC 8414 の 3.3）
    try validateIssuer(of: configuration)
    // httpsであることはOIDCにおいて、IdP側の要件なのでクライアント側で確認することはマストではないが、一応確認
    try validateEndpoints(of: configuration)

    print("[Discovery] 取得成功")
    return configuration
  }

  /// issuer が期待した値と完全に一致することを確認する
  private func validateIssuer(of configuration: OIDServiceConfiguration) throws {

    guard configuration.issuer?.absoluteString == expectedIssuer else {
      print("[Discovery] issuer: 一致しない")
      throw AppAuthGoogleTokenProviderError.discoveryInvalidIssuer
    }
  }

  /// 認可エンドポイントとトークンエンドポイントが https の URL であることを確認する
  private func validateEndpoints(of configuration: OIDServiceConfiguration) throws {

    try validateHTTPS(configuration.authorizationEndpoint, name: "authorization_endpoint")
    try validateHTTPS(configuration.tokenEndpoint, name: "token_endpoint")
  }

  private func validateHTTPS(_ url: URL, name: String) throws {

    guard url.scheme?.lowercased() == "https", url.host() != nil else {
      print("[Discovery] \(name): https の URL ではない")
      throw AppAuthGoogleTokenProviderError.discoveryInvalidEndpoint
    }
  }

  // MARK: - Authorization

  /// AppAuth の認可のエラーを、キャンセルか AppAuthGoogleTokenProviderError に変換する
  private func convertAuthorizationError(_ error: any Error, expectedState: String) -> any Error {

    let nsError = error as NSError

    // Google の画面を閉じた（戻りURLなしで終わった場合は、理由によらず -3 になる）
    if nsError.domain == OIDGeneralErrorDomain,
       nsError.code == OIDErrorCode.userCanceledAuthorizationFlow.rawValue {
      let reason = GoogleTokenProviderError.CancelReason.closedSignInScreen
      print("[Authorization] キャンセル（\(reason)）")
      return GoogleTokenProviderError.canceled(reason)
    }

    // 同意画面で拒否した。state が一致した場合だけキャンセルにする
    // -4 は OIDGeneralErrorDomain では別の意味のため、ドメインも必ず比べる
    if nsError.domain == OIDOAuthAuthorizationErrorDomain,
       nsError.code == OIDErrorCodeOAuthAuthorization.accessDenied.rawValue,
       matchesState(in: nsError, expectedState: expectedState) {
      let reason = GoogleTokenProviderError.CancelReason.accessDenied
      print("[Authorization] キャンセル（\(reason)）")
      return GoogleTokenProviderError.canceled(reason)
    }

    // userInfo には戻りURLのクエリ（認可コードを含むことがある）や state の値が入るため、ドメインとコードだけを出す
    print("[Authorization] 失敗（\(nsError.domain)：\(nsError.code)）")
    return AppAuthGoogleTokenProviderError.authorizationFailed(domain: nsError.domain, code: nsError.code)
  }

  /// エラー応答の state が、リクエストの state と一致するか
  /// AppAuth は error がある戻りURLでは state を照合しないため、
  /// 今回のリクエストに対する拒否かどうかを、アプリ側で確かめる
  /// 方針（access_denied をキャンセルにするのは state の照合の後に限る）に従い、自前実装と同じ結果にするため
  /// この方針は関係のない応答を黙ってキャンセルにせず、失敗として扱うためのもの
  /// 失敗時には画面に失敗の文言を表示し、 state の照合の結果がログ出力される
  private func matchesState(in error: NSError, expectedState: String) -> Bool {

    guard let errorResponse = error.userInfo[OIDOAuthErrorResponseErrorKey] as? [String: Any],
          let state = errorResponse["state"] as? String else {
      print("[Authorization] state: 取り出せない")
      return false
    }
    guard state == expectedState else {
      print("[Authorization] state: 一致しない")
      return false
    }
    print("[Authorization] state: OK")
    return true
  }

  // MARK: - TokenExchange

  /// perform を async に包む
  private func performTokenRequest(_ request: OIDTokenRequest,
                                   originalAuthorizationResponse: OIDAuthorizationResponse) async throws -> OIDTokenResponse {

    try await withCheckedThrowingContinuation { continuation in
      OIDAuthorizationService.perform(request,
                                      originalAuthorizationResponse: originalAuthorizationResponse) { tokenResponse, error in
        if let tokenResponse {
          continuation.resume(returning: tokenResponse)
        } else if let error {
          continuation.resume(throwing: error)
        } else {
          // 3.1.0 では起こらない。引数が型の上では両方 nil になり得るため、continuation を必ず再開する保険
          print("[TokenExchange] 失敗（レスポンスもエラーもない）")
          continuation.resume(throwing: AppAuthGoogleTokenProviderError.tokenExchangeMissingResponse)
        }
      }
    }
  }

  /// perform のエラーを、トークン交換の失敗かIDトークンの確認の失敗かに分けて変換する
  /// AppAuthはトークンリクエストとIDトークンの確認の両方をperformメソッドでおこなうため、この二つの処理のエラーが投げられる
  private func convertTokenExchangeError(_ error: any Error) -> AppAuthGoogleTokenProviderError {

    let nsError = error as NSError

    // IDトークン確認処理の失敗：IDトークンを解析できない（-14）、確認に失敗した（-15）
    let idTokenErrorCodes = [
      OIDErrorCode.idTokenParsingError.rawValue,
      OIDErrorCode.idTokenFailedValidationError.rawValue
    ]
    if nsError.domain == OIDGeneralErrorDomain, idTokenErrorCodes.contains(nsError.code) {
      print("[IDToken] 失敗（\(nsError.domain)：\(nsError.code)）")
      return .idTokenValidationFailed(domain: nsError.domain, code: nsError.code)
    }

    // トークンリクエストの失敗：通信エラー（-5）、200以外（-6）、JSON を読めない（-7）、
    // エラー応答（OIDOAuthTokenErrorDomain。invalid_grant は -10 など）
    // OIDOAuthTokenErrorDomain の userInfo にはエラー応答の内容が入るため、ドメインとコードだけを出す
    print("[TokenExchange] 失敗（\(nsError.domain)：\(nsError.code)）")
    return .tokenExchangeFailed(domain: nsError.domain, code: nsError.code)
  }

  /// トークンレスポンスの内容の確認（自前実装の validateTokenResponseBody と同じ範囲）
  /// AppAuth は token_type を確かめない。id_token がないと IDトークンの確認ごと飛ばして成功にし、
  /// access_token が空でも通すため、ここで確かめる
  /// 値は取り出さず、比べるだけにする
  private func validateTokenResponse(_ tokenResponse: OIDTokenResponse) throws {

    guard tokenResponse.tokenType?.lowercased() == "bearer" else {
      print("[TokenExchange] 失敗（不正なtokenType）")
      throw AppAuthGoogleTokenProviderError.tokenExchangeInvalidTokenType
    }

    guard tokenResponse.idToken?.isEmpty == false else {
      print("[TokenExchange] 失敗（idTokenが空）")
      throw AppAuthGoogleTokenProviderError.tokenExchangeMissingToken
    }

    guard tokenResponse.accessToken?.isEmpty == false else {
      print("[TokenExchange] 失敗（accessTokenが空）")
      throw AppAuthGoogleTokenProviderError.tokenExchangeMissingToken
    }

    print("[TokenExchange] OIDTokenResponseの確認: OK")
  }
}
