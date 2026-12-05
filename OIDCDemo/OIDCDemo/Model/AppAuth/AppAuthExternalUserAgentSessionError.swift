//
//  AppAuthExternalUserAgentSessionError.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/05.
//

import Foundation

/// AppAuthExternalUserAgentSession の失敗。
/// AppAuth が返すエラー（画面を閉じた、同意画面で拒否、開始できないなど）は、ここには入れない（⑤で変換する）。
nonisolated enum AppAuthExternalUserAgentSessionError: Error {
  /// 表示元の UIViewController が見つからない
  case noPresentingViewController
  /// 同じ AppAuthExternalUserAgentSession で start を2回呼んだ
  case alreadyStarted
  /// present のコールバックに、レスポンスもエラーもない
  case missingResponse
}
