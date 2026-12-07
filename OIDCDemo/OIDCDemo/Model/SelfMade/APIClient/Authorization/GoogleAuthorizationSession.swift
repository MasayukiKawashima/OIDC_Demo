//
//  GoogleAuthorizationSession.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/11/26.
//

import AuthenticationServices
import UIKit

/// ブラウザで認可 URL を開き、戻ってきた URL を返すクラス
/// ブラウザでの認可リクエスト1回分。サインインのたびに作り、start() は1回だけ呼ぶ
final class GoogleAuthorizationSession: NSObject {

  // MARK: - Properties

  private let prefersEphemeral: Bool

  private var session: ASWebAuthenticationSession?
  private var continuation: CheckedContinuation<URL, any Error>?
  private var anchor: ASPresentationAnchor?

  private var isStarted = false

  // MARK: - Init

  init(prefersEphemeral: Bool) {

    self.prefersEphemeral = prefersEphemeral

    super.init()
  }

  // MARK: - Methods

  // MARK: - Start

  /// ブラウザで認可 URL を開き、callbackScheme の URL へリダイレクトされたら、その URL をそのまま返す
  /// 画面を閉じた場合は GoogleTokenProviderError.canceled、開始できない場合などは GoogleAuthorizationError を投げる
  func start(authorizationRequestURL: URL, callbackScheme: String) async throws -> URL {

    // 同じインスタンスでの2回目の呼び出しを止める
    guard !isStarted else {
      throw GoogleAuthorizationError.alreadyStarted
    }
    isStarted = true

    // ブラウザを開く前に、失敗し得る準備をすべて済ませる
    // 表示先のウインドウを探す
    let anchor = try findPresentationAnchor()
    self.anchor = anchor

    // ブラウザを開き、完了ハンドラーで resume されるまで待つ
    // クロージャーの中身はすぐに最後まで実行され、クロージャーを抜けたところで start() は中断する
    // resume されると、withCheckedThrowingContinuation が resume で渡された値を返し（失敗ならエラーを投げ）、
    // ここから再開する。戻り値は callbackURL に入る
    let callbackURL: URL = try await withCheckedThrowingContinuation { continuation in

      // 中断している start() を、後で再開させるための引換券を保持する
      self.continuation = continuation

      // ASWebAuthenticationSession（ブラウザ）を作る
      let session = ASWebAuthenticationSession(
        url: authorizationRequestURL,
        callback: .customScheme(callbackScheme)
      ) { callbackURL, error in
        // ブラウザでのやり取りが終わったときに呼ばれる
        // （リダイレクトを受け取って自動で閉じたとき、キャンセルしたとき、失敗したとき）
        // handleCompletion → finish で、この結果（成功なら URL、失敗ならエラー）を渡して resume する
        self.handleCompletion(callbackURL: callbackURL, error: error)
      }

      session.presentationContextProvider = self
      session.prefersEphemeralWebBrowserSession = prefersEphemeral
      self.session = session

      // ブラウザを開き、開始できたかを戻り値で判定する
      // 開始できなければ完了ハンドラーは呼ばれないため、ここで resume する
      if session.start() {
        print("[Authorization] ブラウザを開いた")
      } else {
        print("[Authorization] 失敗（開始できない）")
        finish(with: .failure(GoogleAuthorizationError.cannotStart))
      }
    }
    return callbackURL
  }

  // MARK: - ASWebAuthenticationSession Completion

  /// 完了ハンドラーの結果を、成功・失敗に振り分ける
  private func handleCompletion(callbackURL: URL?, error: (any Error)?) {

    if let callbackURL {
      print("[Authorization] コールバックを受信")
      finish(with: .success(callbackURL))
    } else if let sessionError = error as? ASWebAuthenticationSessionError, sessionError.code == .canceledLogin {
      let reason = GoogleTokenProviderError.CancelReason.closedSignInScreen
      print("[Authorization] キャンセル（\(reason)）")
      finish(with: .failure(GoogleTokenProviderError.canceled(reason)))
    } else if let error {
      let nsError = error as NSError
      print("[Authorization] 失敗（\(nsError.domain) \(nsError.code)）")
      finish(with: .failure(error))
    } else {
      print("[Authorization] 失敗（URL もエラーもない）")
      finish(with: .failure(GoogleAuthorizationError.missingCallbackURL))
    }
  }

  // MARK: - HelperMethods

  /// 前面にあるシーンのキーウインドウを探す
  private func findPresentationAnchor() throws -> ASPresentationAnchor {

    let windowScene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }

    guard let window = windowScene?.keyWindow else {
      print("[Authorization] 失敗（表示先のウインドウがない）")
      throw GoogleAuthorizationError.noPresentationAnchor
    }
    return window
  }

  /// continuation を1回だけ resume し、ブラウザを開いている間の状態を片付ける
  private func finish(with result: Result<URL, any Error>) {

    continuation?.resume(with: result)
    continuation = nil
    session = nil
    anchor = nil
  }
}

// MARK: - ASWebAuthenticationPresentationContextProviding

extension GoogleAuthorizationSession: ASWebAuthenticationPresentationContextProviding {

  /// ASWebAuthenticationSession が、ブラウザを表示する直前に、表示先のウインドウを尋ねるために呼ぶメソッド
  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {

    guard let anchor else {
      preconditionFailure("start() でウインドウを決めてからセッションを開始している")
    }
    return anchor
  }
}
