//
//  EraseKeychainButton.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/07.
//

import SwiftUI

/// 「Keychainのデータを削除してサインアウト」ボタン。見た目だけを持ち、押したときの処理と無効化（.disabled）は呼び出し側で行う。
struct EraseKeychainButton: View {

  let action: () -> Void

  var body: some View {
    Button(role: .destructive, action: action) {
      Text("Keychainのデータを削除してサインアウト")
        .frame(maxWidth: .infinity)
    }
  }
}

#Preview {
  List {
    Section {
      EraseKeychainButton {}
    }
  }
}
