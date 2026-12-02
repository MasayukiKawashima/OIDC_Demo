//
//  GoogleAuthorizationClientProtocol.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/02.
//


import Foundation

/// 認可リクエストの窓口
protocol GoogleAuthorizationClientProtocol {
  /// ブラウザで認可リクエストを1回行い、リダイレクトで戻ってきた URL を確認して認可コードを返す。
  /// ユーザーがやめた場合は GoogleTokenProviderError.canceled を投げる
  func authorize(_ request: GoogleAuthorizationRequest) async throws -> Secret
}
