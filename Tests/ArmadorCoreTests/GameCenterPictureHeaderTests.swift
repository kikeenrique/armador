//
//  GameCenterPictureHeaderTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("The header of a Game Center picture")
struct GameCenterPictureHeaderTests {
    /// A JPEG of 640 by 480 pixels as far as its frame: a segment to skip, a Huffman table, whose marker lies
    /// among the frames' and is none, a fill byte, and the frame.
    private static let jpeg: [UInt8] = [
        0xFF, 0xD8, 0xFF, 0xE0, 0, 4, 0xFF, 0xC0, 0xFF, 0xC4, 0, 3, 0,
        0xFF, 0xFF, 0xC2, 0, 11, 8, 0x01, 0xE0, 0x02, 0x80, 1, 1, 0x11, 0
    ]

    /// TIFFs of 300 by 200 pixels, one in each byte order: the width as a long, the height as a short.
    private static let littleTIFF: [UInt8] = [
        0x49, 0x49, 42, 0, 8, 0, 0, 0, 2, 0,
        0x00, 0x01, 4, 0, 1, 0, 0, 0, 0x2C, 0x01, 0, 0,
        0x01, 0x01, 3, 0, 1, 0, 0, 0, 0xC8, 0, 0, 0
    ]
    private static let bigTIFF: [UInt8] = [
        0x4D, 0x4D, 0, 42, 0, 0, 0, 8, 0, 2,
        0x01, 0x00, 0, 4, 0, 0, 0, 1, 0, 0, 0x01, 0x2C,
        0x01, 0x01, 0, 3, 0, 0, 0, 1, 0, 0xC8, 0, 0
    ]

    @Test("a PNG, a JPEG and a TIFF give their format and pixels", arguments: [
        (GameCenterFixture.png(width: 1024, height: 768), GameCenterPictureHeader.Format.png, 1024, 768),
        (Data(jpeg), .jpeg, 640, 480),
        (Data(littleTIFF), .tiff, 300, 200),
        (Data(bigTIFF), .tiff, 300, 200)
    ])
    func valid(data: Data, format: GameCenterPictureHeader.Format, width: Int, height: Int) throws {
        // Given/When: a file of the format, and the same bytes as a part of longer data.
        let header = try #require(GameCenterPictureHeader(data))
        let slice = GameCenterPictureHeader((Data([1, 2, 3]) + data).dropFirst(3))

        // Then: both read the same.
        #expect(header.format == format)
        #expect(header.pixelSize == GameCenterPixelSize(width: width, height: height))
        #expect(slice == header)
    }

    @Test("a text, an empty file and a picture of no pixels are no picture", arguments: [
        Data("This is a text, not a picture.".utf8), Data(), GameCenterFixture.png(width: 0, height: 10)
    ])
    func noPicture(data: Data) {
        // Given/When/Then: nothing is read.
        #expect(GameCenterPictureHeader(data) == nil)
    }

    @Test("a file cut anywhere before its size is no picture", arguments: [
        (Data(GameCenterFixture.png(width: 1024, height: 768).prefix(24)), 24),
        (Data(jpeg), 23),
        (Data(littleTIFF), 32)
    ])
    func truncated(data: Data, needed: Int) {
        // Given/When: every shorter start of the file.
        let read = (0 ..< needed).filter { GameCenterPictureHeader(data.prefix($0)) != nil }

        // Then: none reads, and the start that holds the size does.
        #expect(read.isEmpty)
        #expect(GameCenterPictureHeader(data.prefix(needed)) != nil)
    }
}
