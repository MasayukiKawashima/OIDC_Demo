//
//  AppAuthNetworkConfiguration.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/04.
//

import Foundation
import AppAuth

/// AppAuth が通信（Discovery、トークン交換）に使う URLSession を設定する。
/// setSession は AppAuth 全体に効くため、OIDCDemoApp の起動時に1回だけ呼ぶ。
enum AppAuthNetworkConfiguration {

  /// AppAuth を使う部品を組み立てる前に呼ぶ。
  static func apply() {

    // 自前実装（GoogleDiscoveryClient、GoogleTokenExchangeClient）と同じく、
    // レスポンス（トークンを含む）を端末のキャッシュに残さないため .ephemeral にする
    let configuration = URLSessionConfiguration.ephemeral
    configuration.urlCache = nil
    OIDURLSessionProvider.setSession(URLSession(configuration: configuration))
  }
}
