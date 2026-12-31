//
//  GameCenterPictureUpload.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// A picture App Store Connect has created and how it wants the bytes sent.
public struct GameCenterPictureUpload: Equatable, Sendable {
    /// One request that sends some of the bytes.
    public struct Part: Equatable, Sendable {
        /// The HTTP method App Store Connect asks for.
        public let method: String
        public let url: URL
        /// Where in the file the part starts.
        public let offset: Int
        /// How many bytes it has.
        public let length: Int
        public let headers: [String: String]

        public init(method: String, url: URL, offset: Int, length: Int, headers: [String: String] = [:]) {
            self.method = method
            self.url = url
            self.offset = offset
            self.length = length
            self.headers = headers
        }

        /// The part's bytes of `data`; nil when the file does not hold them.
        func bytes(of data: Data) -> Data? {
            guard offset >= 0, length > 0, length <= data.count, offset <= data.count - length else {
                return nil
            }
            return Data(data.dropFirst(offset).prefix(length))
        }
    }

    /// App Store Connect's id of the picture.
    public let id: String
    public let parts: [Part]

    public init(id: String, parts: [Part]) {
        self.id = id
        self.parts = parts
    }
}
