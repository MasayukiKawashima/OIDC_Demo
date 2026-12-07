//
//  AuthImplementation.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/04.
//

import Foundation

/// サインインの実装（自前実装と AppAuth版）。
/// 2つの実装で違うのは、GoogleTokenProvider と自社トークンの保存先だけ。
nonisolated enum AuthImplementation {

  case selfMade
  case appAuth

  /// 自社トークンの保存先。片方でサインインした状態がもう片方に混ざらないよう、実装ごとに分ける
  var keychainService: KeychainService {
    switch self {
    case .selfMade: .selfMade
    case .appAuth: .appAuth
    }
  }
}
