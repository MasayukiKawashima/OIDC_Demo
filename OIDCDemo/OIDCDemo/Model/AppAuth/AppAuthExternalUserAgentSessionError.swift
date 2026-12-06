//
//  AppAuthExternalUserAgentSessionError.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/12/05.
//

import Foundation

/// AppAuthExternalUserAgentSession の失敗。
nonisolated enum AppAuthExternalUserAgentSessionError: Error {

  case noPresentingViewController
  case alreadyStarted
  case missingResponse
}
