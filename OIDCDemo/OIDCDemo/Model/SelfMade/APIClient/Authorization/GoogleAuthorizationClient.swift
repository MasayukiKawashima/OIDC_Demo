//
//  GoogleAuthorizationClient.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/02.
//


import Foundation

/// 認可リクエストの窓口。
/// 呼ばれるたびに GoogleAuthorizationSession を新しく作り、ブラウザでのやり取りを1回行う
/// 他の APIClient と違い nonisolated にしていない。UIKit を使う GoogleAuthorizationSession が MainActor のため、
/// それを作って呼び出すこの Client も MainActor のままにしている
struct GoogleAuthorizationClient: GoogleAuthorizationClientProtocol {

  // MARK: - Properties

  private let prefersEphemeral: Bool

  // MARK: - Init

  init(prefersEphemeral: Bool = true) {

    self.prefersEphemeral = prefersEphemeral
  }

  // MARK: - Authorize

  func authorize(authorizationEndpoint: URL,redirectURI: String,state: String,nonce: String,codeChallenge: String,codeChallengeMethod: String) async throws -> Secret {

    // 認可URL組み立て
    let url = try authorizationRequestURL(authorizationEndpoint: authorizationEndpoint,
                                          redirectURI: redirectURI,
                                          state: state,
                                          nonce: nonce,
                                          codeChallenge: codeChallenge,
                                          codeChallengeMethod: codeChallengeMethod)
    
    // redirect_uri からスキーム（逆順クライアントID）を取り出す
    let scheme = try callbackScheme(redirectURI: redirectURI)

    // GoogleAuthorizationSessionの作成
    let session = GoogleAuthorizationSession(prefersEphemeral: self.prefersEphemeral)

    // セッション開始
    let callbackURL = try await session.start(authorizationRequestURL: url, callbackScheme: scheme)

    // authorizationCode()の実行、Secretの返却
    do {
      let code = try authorizationCode(from: callbackURL, expectedURI: redirectURI, expectedState: state)
      print("[Authorization] 成功")
      return code
    } catch GoogleTokenProviderError.canceled(let reason) {
      print("[Authorization] キャンセル（\(reason)）")
      throw GoogleTokenProviderError.canceled(reason)
    } catch {
      print("[Authorization] 失敗（\(error)）")
      throw error
    }
  }

  // MARK: - HelperMethods

  /// リクエストURL組み立て
  private func authorizationRequestURL(authorizationEndpoint: URL,redirectURI: String,state: String,nonce: String,codeChallenge: String,codeChallengeMethod: String) throws -> URL {

    // ベース
    guard var urlComponents = URLComponents(url: authorizationEndpoint, resolvingAgainstBaseURL: false) else {
      print("[Authorization] 失敗（認可エンドポイントを読めない）")
      throw GoogleAuthorizationError.invalidAuthorizationURL
    }

    // クエリパラメータ
    let parameters = [
      URLQueryItem(name: "client_id", value: AppConfig.googleClientID),
      URLQueryItem(name: "redirect_uri", value: redirectURI),
      URLQueryItem(name: "response_type", value: "code"),
      URLQueryItem(name: "scope", value: "openid profile"),
      URLQueryItem(name: "state", value: state),
      URLQueryItem(name: "nonce", value: nonce),
      URLQueryItem(name: "code_challenge", value: codeChallenge),
      URLQueryItem(name: "code_challenge_method", value: codeChallengeMethod),
    ]

    // パラメータ埋め込み
    urlComponents.queryItems = (urlComponents.queryItems ?? []) + parameters

    guard let url = urlComponents.url else {
      print("[Authorization] 失敗（認可 URL を組み立てられない）")
      throw GoogleAuthorizationError.invalidAuthorizationURL
    }
    return url
  }

  /// redirect_uri からスキーム（逆順クライアントID）を取り出す
  /// ASWebAuthenticationSession は、このスキームの URL へリダイレクトされると、ブラウザを閉じて完了ハンドラーを呼ぶ
  private func callbackScheme(redirectURI: String) throws -> String {

    guard let scheme = URLComponents(string: redirectURI)?.scheme else {
      print("[Authorization] 失敗（redirect_uri からスキームを取り出せない）")
      throw GoogleAuthorizationError.invalidRedirectURI
    }
    return scheme
  }

  private func authorizationCode(from callbackURL: URL, expectedURI: String, expectedState: String) throws -> Secret {

    // 戻りURLがredirect_uriと一致するか
    guard matchesRedirectURI(callbackURL: callbackURL, expectedURI: expectedURI),
          let components = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false) else {

      throw GoogleAuthorizationError.unexpectedCallback
    }
    print("[Authorization] redirect_uri: 一致")
    let queryItems = components.queryItems ?? []

    // stateの照合
    guard try queryValue(named: "state", in: queryItems) == expectedState else {
      throw GoogleAuthorizationError.stateMismatch
    }
    print("[Authorization] state: OK")

    // errorパラメータの有無の確認
    if let errorCode = try queryValue(named: "error", in: queryItems) {
      // 同意画面での拒否は、画面を閉じたのと同じくキャンセルとして扱う。
      if errorCode == "access_denied" {
        throw GoogleTokenProviderError.canceled(.accessDenied)
      }
      throw GoogleAuthorizationError.authorizationFailed(errorCode)
    }
    // codeの取り出し
    guard let code = try queryValue(named: "code", in: queryItems), !code.isEmpty else {
      throw GoogleAuthorizationError.missingCode
    }
    // Secretで包んでReturn
    return Secret(code)
  }

  /// 戻ってきた URL が、クエリとフラグメントを除いて redirect_uri と一致するか
  private func matchesRedirectURI(callbackURL: URL, expectedURI: String) -> Bool {

    // queryとfragmentを取り除くため、一旦検証対象のURLをURLComponentsに変換
    guard var target = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false) else {
      return false
    }
    target.query = nil
    target.fragment = nil

    // 検証
    return target.string == expectedURI
  }

  /// クエリから、指定した名前のパラメータの値を取り出す。
  /// ない場合は nil、同じ名前が2つ以上ある場合は失敗にする。
  private func queryValue(named name: String, in queryItems: [URLQueryItem]) throws -> String? {

    let matches = queryItems.filter { $0.name == name }
    guard matches.count <= 1 else {
      throw GoogleAuthorizationError.duplicateParameter
    }
    return matches.first?.value
  }
}
