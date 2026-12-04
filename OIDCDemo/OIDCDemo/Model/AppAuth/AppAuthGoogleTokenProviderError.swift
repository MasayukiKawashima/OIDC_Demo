//
//  AppAuthGoogleTokenProviderError.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/04.
//

import Foundation

import Foundation

/// AppAuthGoogleTokenProvider の失敗（AppAuth版だけの失敗）。
/// キャンセルは共通の GoogleTokenProviderError.canceled で表し、ここには入れない。
nonisolated enum AppAuthGoogleTokenProviderError: Error {

  // MARK: -  Discovery

  /// Discovery の取得に失敗した（AppAuth のエラーの外側のドメインとコード）
  case discoveryFailed(domain: String, code: Int)
  /// Discovery の issuer が期待した値と一致しない
  case discoveryInvalidIssuer
  /// Discovery のエンドポイントが https の URL ではない
  case discoveryInvalidEndpoint

  // MARK: - 仮のケース
  /// 仮のケース。AppAuth版が完了したら削除する
  case notImplemented
}
