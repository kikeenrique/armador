//
//  ReferenceImageCorpusTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("ReferenceImageCorpus")
struct ReferenceImageCorpusTests {
    @Test("the end of a name that reads as a platform's slug is told from a case's own word", arguments: [
        ("card-visonos.png", "visonos"), ("card-mcaos.png", "mcaos"), ("card-iOS.png", "iOS"),
        ("card.watchos.png", "watchos"), ("card-macOS-main.png", "macOS-main"),
        ("photos.png", nil), ("gallery-photos.png", nil), ("setup-bios.png", nil), ("loadedState-_.light.png", nil),
        ("list-main.png", nil), ("tvos.png", nil)
    ])
    func platformLikeSlugs(name: String, slug: String?) {
        // Given: a reference file name. When: its end is read. Then: only a near platform name is a slug.
        #expect(ReferenceImageCorpus.platformLikeSlug(ofName: name) == slug, "\(name)")
    }
}
