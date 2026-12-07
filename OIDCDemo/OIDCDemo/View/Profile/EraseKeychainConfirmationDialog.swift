//
//  EraseKeychainConfirmationDialog.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/07.
//

import SwiftUI

/// 「Keychainのデータを削除」の確認ダイアログ。
/// confirmationDialog はモディファイアのため View には切り出せない。ViewModifier にまとめ、
/// 呼び出し側は .eraseKeychainConfirmationDialog(isPresented:onErase:) で付ける。
struct EraseKeychainConfirmationDialog: ViewModifier {

  @Binding var isPresented: Bool
  /// 「削除する」を押したときの処理。無効化（処理中の二重実行の防止）は呼び出し側で行う
  let onErase: () -> Void

  func body(content: Content) -> some View {

    content.confirmationDialog(
      "Keychainのデータをすべて削除しますか？",
      isPresented: $isPresented,
      titleVisibility: .visible
    ) {
      Button("削除する", role: .destructive, action: onErase)
      Button("キャンセル", role: .cancel) {}
    } message: {
      Text("サインアウトして、このアプリがKeychainに保存したデータ（自社トークン、モックサーバーの会員の記録）をすべて削除します。")
    }
  }
}

extension View {
  /// 「Keychainのデータを削除」の確認ダイアログを付ける。
  func eraseKeychainConfirmationDialog(
    isPresented: Binding<Bool>,
    onErase: @escaping () -> Void
  ) -> some View {

    modifier(EraseKeychainConfirmationDialog(isPresented: isPresented, onErase: onErase))
  }
}
