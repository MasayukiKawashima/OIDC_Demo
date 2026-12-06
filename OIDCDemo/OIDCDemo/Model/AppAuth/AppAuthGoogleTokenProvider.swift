//
//  AppAuthGoogleTokenProvider.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/04.
//

import Foundation
import AppAuth

// AppAuth-iOS による認可、認証処理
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

    // GoogleTokensが返せる段階まできたらこのエラースローは消す
    throw AppAuthGoogleTokenProviderError.notImplemented
  }

  // MARK: - Discovery

  // Discovery を取得し、AppAuth が行わない確認（issuer と https）をしてから返す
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

  // issuer が期待した値と完全に一致することを確認する
  private func validateIssuer(of configuration: OIDServiceConfiguration) throws {
    guard configuration.issuer?.absoluteString == expectedIssuer else {
      print("[Discovery] issuer: 一致しない")
      throw AppAuthGoogleTokenProviderError.discoveryInvalidIssuer
    }
  }

  // 認可エンドポイントとトークンエンドポイントが https の URL であることを確認する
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
}
