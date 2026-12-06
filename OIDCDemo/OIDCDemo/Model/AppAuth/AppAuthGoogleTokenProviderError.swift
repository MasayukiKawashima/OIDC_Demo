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

  case discoveryFailed(domain: String, code: Int)
  case discoveryInvalidIssuer
  case discoveryInvalidEndpoint


  // MARK: - Authorization

  case authorizationRequestGenerationFailed
  case authorizationFailed(domain: String, code: Int)
  case authorizationMissingCode

  // MARK: - 仮のケース
  /// 仮のケース。AppAuth版が完了したら削除する
  case notImplemented
}
