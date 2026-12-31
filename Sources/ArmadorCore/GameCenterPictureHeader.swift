//
//  GameCenterPictureHeader.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What a picture file says of itself, whatever its name says: its format and its size in pixels.
struct GameCenterPictureHeader: Equatable {
    /// A format Apple's pages name for an achievement's or a leaderboard's picture.
    enum Format: String, CaseIterable {
        case png = "PNG"
        case jpeg = "JPEG"
        case tiff = "TIFF"
    }

    let format: Format
    let pixelSize: GameCenterPixelSize

    /// Reads the start of `data`; nil when it is none of the formats or ends before its size.
    init?(_ data: Data) {
        let bytes = Bytes(data: data)
        let size: GameCenterPixelSize?
        if data.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) {
            format = .png
            size = Self.png(bytes)
        } else if data.starts(with: [0xFF, 0xD8, 0xFF]) {
            format = .jpeg
            size = Self.jpeg(bytes)
        } else if data.starts(with: [0x49, 0x49, 42, 0]) {
            format = .tiff
            size = Self.tiff(bytes, isLittleEndian: true)
        } else if data.starts(with: [0x4D, 0x4D, 0, 42]) {
            format = .tiff
            size = Self.tiff(bytes, isLittleEndian: false)
        } else {
            return nil
        }
        guard let size, size.width > 0, size.height > 0 else {
            return nil
        }
        pixelSize = size
    }
}

extension GameCenterPictureHeader {
    /// A file's bytes by their place in it; a place past the end gives nil.
    private struct Bytes {
        let data: Data

        /// The number written in `count` bytes at `offset`.
        func number(at offset: Int, count: Int, isLittleEndian: Bool = false) -> Int? {
            guard offset >= 0, offset <= data.count - count else {
                return nil
            }
            let bytes = Array(data.dropFirst(offset).prefix(count))
            return (isLittleEndian ? bytes.reversed() : bytes).reduce(0) { $0 << 8 | Int($1) }
        }
    }

    private static func size(width: Int?, height: Int?) -> GameCenterPixelSize? {
        guard let width, let height else {
            return nil
        }
        return GameCenterPixelSize(width: width, height: height)
    }

    /// A PNG's first chunk is its header, `IHDR`, which opens with the two sides.
    private static func png(_ bytes: Bytes) -> GameCenterPixelSize? {
        guard bytes.number(at: 12, count: 4) == 0x4948_4452 else {
            return nil
        }
        return size(width: bytes.number(at: 16, count: 4), height: bytes.number(at: 20, count: 4))
    }

    /// A JPEG gives its sides in its frame, after segments of any number that each tell their length.
    private static func jpeg(_ bytes: Bytes) -> GameCenterPixelSize? {
        var offset = 2
        while bytes.number(at: offset, count: 1) == 0xFF, let marker = bytes.number(at: offset + 1, count: 1) {
            switch marker {
            case 0xFF:
                // A segment may be preceded by any number of these.
                offset += 1
            case 0x01,
                 0xD0 ... 0xD7:
                // These markers stand alone, with no length after them.
                offset += 2
            case 0xC0 ... 0xC3,
                 0xC5 ... 0xC7,
                 0xC9 ... 0xCB,
                 0xCD ... 0xCF:
                return size(width: bytes.number(at: offset + 7, count: 2), height: bytes.number(at: offset + 5, count: 2))
            case 0xD8 ... 0xDA:
                // The picture's data, or its end, before any frame.
                return nil
            default:
                guard let length = bytes.number(at: offset + 2, count: 2), length >= 2 else {
                    return nil
                }
                offset += 2 + length
            }
        }
        return nil
    }

    /// A TIFF gives its sides as two fields of its first directory, which may lie anywhere in the file.
    private static func tiff(_ bytes: Bytes, isLittleEndian: Bool) -> GameCenterPixelSize? {
        func number(at offset: Int, count: Int) -> Int? {
            bytes.number(at: offset, count: count, isLittleEndian: isLittleEndian)
        }
        guard let directory = number(at: 4, count: 4), let fields = number(at: directory, count: 2) else {
            return nil
        }
        var sides: [Int: Int] = [:]
        for field in 0 ..< fields {
            let offset = directory + 2 + field * 12
            guard let tag = number(at: offset, count: 2), let type = number(at: offset + 2, count: 2) else {
                break
            }
            // A side is a short or a long, each at the start of the field's value.
            if tag == 0x100 || tag == 0x101 {
                sides[tag] = number(at: offset + 8, count: type == 3 ? 2 : 4)
            }
        }
        return size(width: sides[0x100], height: sides[0x101])
    }
}
