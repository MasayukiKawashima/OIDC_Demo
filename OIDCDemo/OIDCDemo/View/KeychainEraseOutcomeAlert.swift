//
//  KeychainEraseOutcomeAlert.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/07.
//

import SwiftUI

/// 「Keychainのデータを削除」の結果アラート。
/// alert はモディファイアのため View には切り出せない。ViewModifier にまとめ、
/// 呼び出し側は .keychainEraseOutcomeAlert(_:onDismiss:) で付ける。
/// outcome が nil でなければ表示し、閉じたら onDismiss で結果を nil に戻してもらう。
struct KeychainEraseOutcomeAlert: ViewModifier {

  let outcome: SessionStateModel.KeychainEraseOutcome?
  /// アラートを閉じたときの処理（結果を nil に戻す）
  let onDismiss: () -> Void

  /// 表示の有無は outcome の有無から作る。閉じたら onDismiss で結果を nil に戻してもらう
  /// （閉じる途中で文言が空にならないのは、alert に presenting: で outcome を渡しているため）
  private var isPresented: Binding<Bool> {
    Binding(
      get: { outcome != nil },
      set: { isShowing in
        if !isShowing {
          onDismiss()
        }
      }
    )
  }

  func body(content: Content) -> some View {

    content.alert(
      "Keychainのデータの削除",
      isPresented: isPresented,
      presenting: outcome
    ) { _ in
      Button("OK") {}
    } message: { outcome in
      switch outcome {
      case .succeeded:
        Text("Keychainのデータをすべて削除しました。")
      case .failed:
        Text("Keychainのデータを削除できませんでした。")
      }
    }
  }
}

extension View {
  /// 「Keychainのデータを削除」の結果アラートを付ける。
  func keychainEraseOutcomeAlert(
    _ outcome: SessionStateModel.KeychainEraseOutcome?,
    onDismiss: @escaping () -> Void
  ) -> some View {

    modifier(KeychainEraseOutcomeAlert(outcome: outcome, onDismiss: onDismiss))
  }
}
