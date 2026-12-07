//
//  ProfileHeaderView.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/07.
//

import SwiftUI

/// サインイン後の画面の上部（アイコン、名前、「サインイン中」の表示）。
/// 名前は個人情報のため print に渡さない。
struct ProfileHeaderView: View {

  let name: String

  var body: some View {
    HStack(spacing: 16) {
      Image(systemName: "person.crop.circle.fill")
        .font(.system(size: 52))
        .foregroundStyle(.tint)

      VStack(alignment: .leading, spacing: 4) {
        Text(name)
          .font(.title3.bold())
        Text("サインイン中")
          .font(.footnote)
          .foregroundStyle(.secondary)
      }
    }
    .padding(.vertical, 8)
  }
}

#Preview {
  List {
    Section {
      ProfileHeaderView(name: "山田 太郎")
    }
  }
}
