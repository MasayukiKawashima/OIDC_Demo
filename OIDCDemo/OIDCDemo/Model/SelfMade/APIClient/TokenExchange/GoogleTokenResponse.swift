//
//  GoogleTokenResponse.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/11/29.
//

import Foundation

/// トークンエンドポイントの成功の応答から取り出したトークン。
/// 応答の形（token_type が Bearer、空でない）はクライアントで確認済み。
/// IDトークンの確認はまだ行っていないため、確認が通ったものだけを GoogleTokens に詰め替える。
nonisolated struct GoogleTokenResponse: Sendable {

  let idToken: Secret
  let accessToken: Secret
}
