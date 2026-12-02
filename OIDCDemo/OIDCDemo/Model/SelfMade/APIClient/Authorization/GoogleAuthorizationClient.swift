//
//  GoogleAuthorizationClient.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/02.
//


import Foundation

/// 認可リクエストの窓口。
/// 呼ばれるたびに GoogleAuthorizationSession を新しく作り、ブラウザでのやり取りを1回行う
struct GoogleAuthorizationClient: GoogleAuthorizationClientProtocol {

  // MARK: - Properties

  /// ブラウザで Safari と Cookie を共有しない（エフェメラル）かどうか
  private let prefersEphemeral: Bool

  // MARK: - Init

  init(prefersEphemeral: Bool = true) {
    self.prefersEphemeral = prefersEphemeral
  }

  // MARK: - Authorize

  func authorize(_ request: GoogleAuthorizationRequest) async throws -> Secret {
    // セッションはブラウザでのやり取り1回分を表すため、毎回作る（state などを次のサインインに持ち越さない）
    let session = GoogleAuthorizationSession(request: request, prefersEphemeral: prefersEphemeral)
    return try await session.start()
  }
}
