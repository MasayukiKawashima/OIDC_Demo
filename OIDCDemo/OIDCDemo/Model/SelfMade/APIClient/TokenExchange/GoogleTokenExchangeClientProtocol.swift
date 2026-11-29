//
//  GoogleTokenExchangeClientProtocol.swift
//  OIDCDemo
//
//  Created by 川島真之 on 2026/11/29.
//

import Foundation

protocol GoogleTokenExchangeClientProtocol {

  func fetchTokens(code: Secret,
                   codeVerifier: Secret,
                   redirectURI: String,
                   tokenEndpoint: URL) async throws -> GoogleTokenResponse
}
