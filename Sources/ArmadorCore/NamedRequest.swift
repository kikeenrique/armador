//
//  NamedRequest.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What a request does and what it is about, for the line printed when it is sent again or left unconfirmed.
public struct NamedRequest: Equatable, Sendable, CustomStringConvertible {
    /// The HTTP methods armador sends.
    public enum Method: String, CaseIterable, Sendable {
        /// Reads.
        case get = "GET"
        /// Creates.
        case post = "POST"
        /// Sets values of something that exists.
        case patch = "PATCH"
        /// Sends some of a picture's bytes to their place in it.
        case put = "PUT"
    }

    /// The request's method.
    public let method: Method
    /// What is read, created, changed or sent.
    public let subject: String

    /// The method and the subject.
    public var description: String {
        "\(method.rawValue) \(subject)"
    }

    /// - Parameters:
    ///   - method: The request's method.
    ///   - subject: What is read, created, changed or sent.
    public init(_ method: Method, _ subject: String) {
        self.method = method
        self.subject = subject
    }
}
