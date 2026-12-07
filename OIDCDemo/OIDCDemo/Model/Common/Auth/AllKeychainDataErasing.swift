//
//  AllKeychainDataErasing.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/07.
//

import Foundation

/// 「Keychainのデータを削除」機能を有している画面が依存するプロトコル。
/// サインアウトしてから、このアプリが Keychain に保存したデータをすべて削除する。
@MainActor
protocol AllKeychainDataErasing {

  func eraseAllKeychainData() async
}
