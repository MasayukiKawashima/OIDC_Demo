//
//  OIDCDemoApp.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/10/30.
//

import SwiftUI

@main
struct OIDCDemoApp: App {

  // MARK: - Properties

  // アプリのセッション状態（サインイン状態）を管理するModel
  @State private var sessionState: SessionStateModel

  // MARK: - Init

  // イニシャライザで起動時処理とアプリ内の依存関係の構築を行う
  init() {
    // Keychain の項目の初回削除処理
    // Keychain を読むどの処理よりも先に呼ぶ（false なら起動時の復元をしない）
    let restoresSession = FirstLaunchKeychainReset.run()
    // モックバックエンド構築
    let backend = Self.makeBackend()
    // authServiceの構築
    let authService = Self.makeSelfMadeAuthService(backend: backend, restoresSession: restoresSession)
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

  // MARK: - 依存関係の組み立ての処理（コンポジションルート）

  // MARK: - 共通

  /// バックエンド（モック）とのやり取りの窓口を作る。自前実装とAppAuth版で共通。
  private static func makeBackend() -> BackendClient {
    // モックと IDトークンの確認で、同じ client_id を使う
    let server = MockBackendServer(expectedAudience: AppConfig.googleClientID)
    return BackendClient(server: server)
  }

  // MARK:  - 自前実装

  private static func makeSelfMadeAuthService(backend: BackendClient, restoresSession: Bool) -> AuthService {
    // 自社トークンの保存先は、実装ごとに分ける
    let sessionTokenManager = SessionTokenManager(backend: backend, service: .selfMade)

    return AuthService(

      // prefersEphemeralに渡すBool値を切り替えた場合に起こること
      // true：Safari と Cookie を共有しない（毎回パスワード入力、確認アラートなし）
      // false：共有する（確認アラートが出て、2回目以降はアカウントを選ぶだけ）
      tokenProvider: SelfMadeGoogleTokenProvider(authorizationClient: GoogleAuthorizationClient(prefersEphemeral: true)),
      profileClient: GooglePeopleAPIClient(),
      revocationClient: GoogleTokenRevocationClient(),
      sessionTokenManager: sessionTokenManager,
      backend: backend,
      restoresSession: restoresSession
    )
  }

  // MARK: - AppAuth-iOS実装

}

#Preview {
}
