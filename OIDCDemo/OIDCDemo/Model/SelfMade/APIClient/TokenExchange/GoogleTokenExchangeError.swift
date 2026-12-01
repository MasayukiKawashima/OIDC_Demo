//
//  GoogleTokenExchangeError.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/11/29.
//

import Foundation

nonisolated enum GoogleTokenExchangeError: Error {
  case invalidTokenEndpointURL
  case network
  case invalidResponse
  case unexpectedStatus(Int)
  case tokenRequestFailed(String)
}
