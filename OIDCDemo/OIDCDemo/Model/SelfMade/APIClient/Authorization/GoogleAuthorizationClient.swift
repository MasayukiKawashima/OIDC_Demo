//
//  GoogleAuthorizationClient.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/02.
//


import Foundation

/// 認可リクエストの窓口。
/// 呼ばれるたびに GoogleAuthorizationSession を新しく作り、ブラウザでのやり取りを1回行う
struct GoogleAuthorizationClient: GoogleAuthorizationClientProtocol {

  // MARK: - Properties
  private let prefersEphemeral: Bool

  // MARK: - Init

  init(prefersEphemeral: Bool = true) {
    self.prefersEphemeral = prefersEphemeral
  }

  // MARK: - Authorize

  func authorize(authorizationEndpoint: URL, redirectURI: String, state: String, nonce: String, codeChallenge: String, codeChallengeMethod: String) async throws -> Secret {

    // 認可URL組み立て

    // redirect_uri からスキーム（逆順クライアントID）を取り出す

    // GoogleAuthorizationSessionの作成とstartを実行
    let session = GoogleAuthorizationSession(authorizationEndpoint: authorizationEndpoint,
                                             redirectURI: redirectURI,
                                             state: state,
                                             nonce: nonce,
                                             codeChallenge: codeChallenge,
                                             codeChallengeMethod: codeChallengeMethod,
                                             prefersEphemeral: self.prefersEphemeral)
    
    let callbackURL = try await session.start()
    // GoogleAuthorizationSessionのstartを実行

    // authorizationCode()の実行、Secretの返却
  }

  // MARK: - HelperMethods

  /// リクエストURL組み立て
  private func authorizationRequestURL(authorizationEndpoint: URL,redirectURI: String,state: String,nonce: String,codeChallenge: String,codeChallengeMethod: String) throws -> URL {
    // ベース
    guard var urlComponents = URLComponents(url: authorizationEndpoint, resolvingAgainstBaseURL: false) else {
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
      throw GoogleAuthorizationError.invalidAuthorizationURL
    }
    return url
  }
}
