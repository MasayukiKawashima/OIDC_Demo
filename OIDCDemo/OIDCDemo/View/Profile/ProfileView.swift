//
//  ProfileView.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/11/19.
//
import SwiftUI

/// サインイン後の画面。名前とサインイン日時（どちらもモックの会員情報APIから受け取ったもの）とサインアウトボタン、「Keychainのデータを削除」ボタンを表示する。
/// トークン、sub、検証結果などの内部情報は表示しない。
struct ProfileView: View {

  // MARK: - Properties

  /// 会員情報。名前は個人情報のため print に渡さない
  let memberInfo: MemberInfo

  /// サインアウトしか呼べない形で定義
  let signOutPerformer: any SignOutPerforming

  /// Keychainのデータの全削除しか呼べない形で定義
  let allKeychainDataEraser: any AllKeychainDataErasing

  /// サインアウトか削除の処理中かどうか（どちらのボタンも2回押せないようにする）
  @State private var isProcessing = false

  /// 「Keychainのデータを削除」の確認ダイアログを出すか
  @State private var isShowingEraseConfirmation = false

  // MARK: - Body

  var body: some View {
    NavigationStack {
      List {
        Section {
          ProfileHeaderView(name: memberInfo.name)
        }

        Section {
          SignedInAtRow(signedInAt: memberInfo.signedInAt)
        }

        Section {
          SignOutButton {
            startSignOut()
          }
          .disabled(isProcessing)
        }

        Section {
          EraseKeychainButton {
            isShowingEraseConfirmation = true
          }
          .disabled(isProcessing)
          .eraseKeychainConfirmationDialog(isPresented: $isShowingEraseConfirmation) {
            startEraseKeychainData()
          }
        }
        .listSectionSpacing(80)
      }
      .navigationTitle("プロフィール")
    }
  }

  // MARK: - Methods

  private func startSignOut() {

    guard !isProcessing else { return }
    isProcessing = true
    // 終わると SessionStateModel の状態が変わり、RootView が SignInView に切り替える
    Task { await signOutPerformer.signOut() }
  }

  private func startEraseKeychainData() {

    guard !isProcessing else { return }
    isProcessing = true
    Task { await allKeychainDataEraser.eraseAllKeychainData() }
  }
}

// MARK: - Preview

/// プレビュー用のサインアウトの相手。何もしない。
private struct PreviewSignOutPerformer: SignOutPerforming {

  func signOut() async {}
}

/// プレビュー用の「Keychainのデータを削除」の相手。何もしない。
private struct PreviewAllKeychainDataEraser: AllKeychainDataErasing {

  func eraseAllKeychainData() async {}
}

#Preview {
  ProfileView(
    memberInfo: MemberInfo(name: "山田 太郎", signedInAt: .now),
    signOutPerformer: PreviewSignOutPerformer(),
    allKeychainDataEraser: PreviewAllKeychainDataEraser()
  )
}
