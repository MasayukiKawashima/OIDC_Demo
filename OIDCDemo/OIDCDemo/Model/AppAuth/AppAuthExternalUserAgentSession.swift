//
//  AppAuthExternalUserAgentSession.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/05.
//

import UIKit
import AppAuth

/// AppAuth の present でブラウザを開き、認可レスポンスを返すクラス
/// ブラウザでの認可リクエスト1回分。サインインのたびに作り、start(request:) は1回だけ呼ぶ
///
/// このクラスは OIDExternalUserAgentSession に準拠しているのではなく、
/// present が返す OIDExternalUserAgentSession をコールバックまで保持し、async に包む入れ物である
final class AppAuthExternalUserAgentSession {

  // MARK: - Properties

  private let prefersEphemeral: Bool

  // present が返す進行中のフロー
  // AppAuth の中ではこのオブジェクトへの参照が弱いため、コールバックまで強い参照で持つ
  // 持たないとフローごと解放され、コールバックが呼ばれず、start が再開しなくなる
  private var flowSession: (any OIDExternalUserAgentSession)?
  private var continuation: CheckedContinuation<OIDAuthorizationResponse, any Error>?

  private var isStarted = false

  // MARK: - Init

  init(prefersEphemeral: Bool) {

    self.prefersEphemeral = prefersEphemeral
  }

  // MARK: - Start

  /// ブラウザで認可リクエストを行い、AppAuth が戻りURLを確認した結果（認可レスポンス）を返す
  /// AppAuth が返すエラー（画面を閉じた、同意画面で拒否、開始できないなど）は、変換せずにそのまま投げる
  func start(request: OIDAuthorizationRequest) async throws -> OIDAuthorizationResponse {

    // 同じインスタンスでの2回目の呼び出しを止める
    guard !isStarted else {
      throw AppAuthExternalUserAgentSessionError.alreadyStarted
    }
    isStarted = true

    // ブラウザを表示するViewControllerを抽出
    let presentingViewController = try findPresentingViewController()

    // present を呼び、コールバックで resume されるまで待つ
    let response: OIDAuthorizationResponse = try await withCheckedThrowingContinuation { continuation in
      self.continuation = continuation

      // AppAuth が認可URLを組み立て、ASWebAuthenticationSession でブラウザを開く
      // 戻りURLの確認（リダイレクトURI → error → state → code）も AppAuth が行い、結果をコールバックで返す
      let flowSession = OIDAuthorizationService.present(
        request,
        presenting: presentingViewController,
        prefersEphemeralSession: prefersEphemeral
      ) { response, error in
        self.handleCompletion(response: response, error: error)
      }

      // ブラウザを開けなかった場合、present は戻る前にコールバックを呼ぶ（continuation は finish で nil になる）
      // continuation が残っていれば、フローは進行中のため、コールバックまでOIDExternalUserAgentSessionを保持する
      // 残っていなければ、すでに終わっているため、保持も出力もしない
      if self.continuation != nil {
        self.flowSession = flowSession
        print("[Authorization] ブラウザを開いた")
      }
    }

    return response
  }

  // MARK: - Completion

  /// present のコールバックの結果を、成功・失敗に振り分ける
  private func handleCompletion(response: OIDAuthorizationResponse?, error: (any Error)?) {

    if let response {
      // 成功
      // ここでの成功とはAppAuth がフローを response 付きで終えたということ
      // response付きで終えたということは、リダイレクトURI、error がないこと、state の一致をAppAuthが確認済みということで
      // セッションがほぼほぼ成功したということだが、認可コード含まれているかどうかを一応確認したいのでそれはAppAuthGoogleTokenProviderで行う
      print("[Authorization] コールバックを受信")
      finish(with: .success(response))
    } else if let error {
      // エラー
      // キャンセルと失敗への変換、ドメインとコードの出力はAppAuthGoogleTokenProviderで行う
      finish(with: .failure(error))
    } else {
      // 原因不明の失敗
      print("[Authorization] 失敗（レスポンスもエラーもない）")
      finish(with: .failure(AppAuthExternalUserAgentSessionError.missingResponse))
    }
  }

  // MARK: - HelperMethods

  /// 前面にあるシーンのキーウインドウの rootViewController を返す
  /// AppAuth は、渡されたビューコントローラーの view.window をブラウザの表示先に使うだけのため、
  /// 表示中の画面までたどる必要はない
  private func findPresentingViewController() throws -> UIViewController {

    let windowScene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }

    guard let viewController = windowScene?.keyWindow?.rootViewController else {
      print("[Authorization] 失敗（表示元の画面がない）")
      throw AppAuthExternalUserAgentSessionError.noPresentingViewController
    }
    return viewController
  }

  /// continuation を1回だけ resume し、フローの保持を手放す
  private func finish(with result: Result<OIDAuthorizationResponse, any Error>) {

    continuation?.resume(with: result)
    continuation = nil
    flowSession = nil
  }
}
