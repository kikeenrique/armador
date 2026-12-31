//
//  GameCenterPictureCheck.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Looks at the picture files of a `.gamekit` bundle. Each file is read once and told once, since hundreds of
/// localizations may share a few files.
struct GameCenterPictureCheck {
    /// What a path leads to.
    private enum File {
        case missing
        /// A file whose first bytes are no picture's.
        case unreadable
        case picture(GameCenterPicture, GameCenterPixelSize)
    }

    /// Something true of one file, and the picture keys that name the file.
    private struct Finding {
        let text: String
        let first: String
        var uses = 1
    }

    /// The one size App Store Connect's help pages of achievements and of leaderboards give for a picture.
    static let pixelSize = GameCenterPixelSize(width: 1024, height: 1024)

    /// The bytes of the file at a path inside the bundle; nil when there is no such file.
    private let data: (String) -> Data?
    private var files: [String: File] = [:]
    private var faults: [Finding] = []
    /// The default pictures that cannot be sent, one line each.
    private var defaultFaults: [String] = []

    /// The files that cannot be sent, one line each.
    var problems: [String] {
        faults.map { "\($0.text): used by \($0.uses) localization(s), the first \($0.first)" } + defaultFaults
    }

    init(data: @escaping (String) -> Data?) {
        self.data = data
    }

    private static func add(_ text: String, key: String, to findings: inout [Finding]) {
        if let index = findings.firstIndex(where: { $0.text == text }) {
            findings[index].uses += 1
        } else {
            findings.append(Finding(text: text, first: key))
        }
    }

    /// The picture at `path`, which the picture key `key` names; nil when it is one of the ``problems``.
    mutating func picture(at path: String, key: String) -> GameCenterPicture? {
        switch file(at: path) {
        case .missing:
            Self.add("the picture \(path) does not exist", key: key, to: &faults)
            return nil
        case .unreadable:
            Self.add("the picture \(path) is no PNG or JPEG file", key: key, to: &faults)
            return nil
        case let .picture(picture, pixelSize):
            guard pixelSize == Self.pixelSize else {
                Self.add("the picture \(path) is \(pixelSize) pixels, and App Store Connect takes \(Self.pixelSize)",
                         key: key,
                         to: &faults)
                return nil
            }
            return picture
        }
    }

    /// The default picture of an activity at `path`, which the picture key `key` names; nil when it is one of the
    /// ``problems``. Its pixels are not judged: no page read says which App Store Connect takes.
    mutating func defaultPicture(at path: String, key: String) -> GameCenterPicture? {
        switch file(at: path) {
        case .missing:
            defaultFaults.append("\(key): the picture \(path) does not exist")
            return nil
        case .unreadable:
            defaultFaults.append("\(key): the picture \(path) is no PNG or JPEG file")
            return nil
        case let .picture(picture, _):
            return picture
        }
    }

    private mutating func file(at path: String) -> File {
        if let known = files[path] {
            return known
        }
        let found = read(path)
        files[path] = found
        return found
    }

    private func read(_ path: String) -> File {
        var file = path
        var bytes = data(path)
        // The field is a relative URL, in which a space may be written `%20`.
        if bytes == nil, let decoded = path.removingPercentEncoding, decoded != path {
            file = decoded
            bytes = data(decoded)
        }
        guard let bytes else {
            return .missing
        }
        // A TIFF is read as a picture and refused all the same: the help pages take a PNG or a JPEG alone.
        guard let header = GameCenterPictureHeader(bytes), header.format != .tiff else {
            return .unreadable
        }
        let size = header.pixelSize
        return .picture(GameCenterPicture(path: file, fileSize: bytes.count, pixelSize: size), size)
    }
}
