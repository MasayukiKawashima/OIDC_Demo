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

  // MARK: - fetchVerifiedTokens

  func fetchVerifiedTokens() async throws -> GoogleTokens {
    print("[AppAuth] fetchVerifiedTokens: 開始")
    throw AppAuthGoogleTokenProviderError.notImplemented
  }
}
