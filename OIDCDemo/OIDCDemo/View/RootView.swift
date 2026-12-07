//
//  RootView.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/11/20.
//


import SwiftUI

/// サインイン前とサインイン後の画面を切り替える。
/// 状態は SessionStateModel が持ち、この画面は読むだけにする。
/// 「Keychainのデータを削除」の結果は、押した ProfileView が処理中に消えるため、この画面でアラートにする。
struct RootView: View {

  @Environment(SessionStateModel.self) private var sessionState

  /// 「Keychainのデータを削除」の結果アラートを出すか。閉じたら結果を nil に戻す
  private var isShowingKeychainEraseOutcome: Binding<Bool> {
    Binding(
      get: { sessionState.keychainEraseOutcome != nil },
      set: { isShowing in
        if !isShowing {
          sessionState.clearKeychainEraseOutcome()
        }
      }
    )
  }

  var body: some View {
    Group {
      switch sessionState.phase {
      case .restoring:
        ProgressView()
      case .signedOut:
        SignInView(signInPerformer: sessionState)
      case .signedIn(let memberInfo):
        ProfileView(
          memberInfo: memberInfo,
          signOutPerformer: sessionState,
          allKeychainDataEraser: sessionState
        )
      }
    }
    .alert(
      "Keychainのデータの削除",
      isPresented: isShowingKeychainEraseOutcome,
      presenting: sessionState.keychainEraseOutcome
    ) { _ in
      Button("OK") {}
    } message: { outcome in
      switch outcome {
      case .succeeded:
        Text("Keychainのデータを削除しました。")
      case .failed:
        Text("Keychainのデータを削除できませんでした。")
      }
    }
  }
}
