//
//  SignedInAtRow.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/07.
//

import SwiftUI

/// サインイン日時の行。モックの会員情報APIから受け取った日時を表示する。
struct SignedInAtRow: View {

  let signedInAt: Date

  var body: some View {
    LabeledContent("サインイン日時") {
      Text(signedInAt, format: .dateTime.year().month().day().hour().minute())
    }
  }
}

#Preview {
  List {
    Section {
      SignedInAtRow(signedInAt: .now)
    }
  }
}
