//
//  GoogleAuthorizationRequest.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/02.
//

import Foundation

/// 認可リクエスト1回分の値。サインインのたびに fetchVerifiedTokens() の中で作る。
nonisolated struct GoogleAuthorizationRequest: Sendable {
  let authorizationEndpoint: URL
  let redirectURI: String
  let state: String
  let nonce: String
  let codeChallenge: String
  let codeChallengeMethod: String
}
