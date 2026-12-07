//
//  OIDCDemoApp.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/10/30.
//

import SwiftUI

@main
struct OIDCDemoApp: App {

  // MARK: - Auth実装の切り替え

  /// Auth実装を切り替えるためのプロパティ。.selfMade（自前実装）か .appAuth（AppAuth-iOS版）を指定する。
  /// 切り替える前に、アプリでサインアウトしてください。
  private static let authImplementation: AuthImplementation = .selfMade

  // MARK: - Properties

  // アプリのセッション状態（サインイン状態）を管理するModel
  @State private var sessionState: SessionStateModel

  // MARK: - Init

  // イニシャライザで起動時処理とアプリ内の依存関係の構築を行う
  init() {
    // Keychain の項目の初回削除処理
    // Keychain を読むどの処理よりも先に呼ぶ（false なら起動時の復元をしない）
    let restoresSession = FirstLaunchKeychainReset.run()
    // モックバックエンド構築（2つの実装で共通）
    let backend = Self.makeBackend()
    // AppAuth が通信に使う URLSession の設定（AppAuth 全体に効くため、起動時に1回だけ行う）
    AppAuthNetworkConfiguration.apply()
    // authServiceの構築
    // 一時的に AppAuth版を使う（手順3の切り替えで置き換える）
    let authService = Self.makeAuthService(implementation: Self.authImplementation, backend: backend, restoresSession: restoresSession)
    // sessionStateModelの構築
    let sessionState = SessionStateModel(authService: authService)
    _sessionState = State(initialValue: sessionState)
    // 起動時のサインイン状態の復元
    Task { await sessionState.restore() }
  }

  // MARK: - Body

  var body: some Scene {
    WindowGroup {
      RootView()
        .environment(sessionState)
    }
  }

  // MARK: - BackEnd組み立て

  /// バックエンド（モック）とのやり取りの窓口を作る。自前実装とAppAuth版で共通。
  private static func makeBackend() -> BackendClient {
    // モックと IDトークンの確認で、同じ client_id を使う
    let server = MockBackendServer(expectedAudience: AppConfig.googleClientID)
    return BackendClient(server: server)
  }

  // MARK: - AuthServiceの組み立て

  /// 指定した実装の AuthService を作る。
  /// 2つの実装で違うのは、GoogleTokenProvider と自社トークンの保存先だけで、それ以外の部品は共通。
  private static func makeAuthService(implementation: AuthImplementation,
                                      backend: BackendClient,
                                      restoresSession: Bool) -> AuthService {
    // 自社トークンの保存先は、実装ごとに分ける
    let sessionTokenManager = SessionTokenManager(backend: backend, service: implementation.keychainService)

    return AuthService(
      tokenProvider: makeTokenProvider(implementation),
      profileClient: GooglePeopleAPIClient(),
      revocationClient: GoogleTokenRevocationClient(),
      sessionTokenManager: sessionTokenManager,
      backend: backend,
      restoresSession: restoresSession
    )
  }

  /// 実装ごとの GoogleTokenProvider を作る。
  private static func makeTokenProvider(_ implementation: AuthImplementation) -> any GoogleTokenProvider {
    switch implementation {
    case .selfMade:
      // prefersEphemeralに渡すBool値を切り替えた場合に起こること
      // true：Safari と Cookie を共有しない（毎回パスワード入力、確認アラートなし）
      // false：共有する（確認アラートが出て、2回目以降はアカウントを選ぶだけ）
      return SelfMadeGoogleTokenProvider(authorizationClient: GoogleAuthorizationClient(prefersEphemeral: true))
    case .appAuth:
      return AppAuthGoogleTokenProvider()
    }
  }
}
