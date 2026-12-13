//
//  LicenceSignature.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How one licence is told apart from its file's opening text: a phrase of its title line, or a group of
/// phrases that its first paragraphs always hold. Matching is on lowercased text with whitespace runs
/// collapsed to one space (``CodeStyleLicence/identifier(of:)``).
public struct LicenceSignature: Equatable, Sendable {
    /// The licences armador recognises, in the order they are tried. The order matters: the LGPL's text
    /// quotes the GPL's name, so it comes first, and the three-clause BSD text holds all of the two-clause
    /// one's.
    public static let known: [LicenceSignature] = [
        LicenceSignature(identifier: "LGPL-3.0",
                         titles: [],
                         phrases: [["gnu lesser general public license", "version 3, 29 june 2007"]]),
        LicenceSignature(identifier: "GPL-3.0",
                         titles: [],
                         phrases: [["gnu general public license", "version 3, 29 june 2007"]]),
        LicenceSignature(identifier: "Apache-2.0", titles: [], phrases: [["apache license", "version 2.0"]]),
        LicenceSignature(identifier: "MPL-2.0", titles: [], phrases: [["mozilla public license", "2.0"]]),
        LicenceSignature(identifier: "BSD-3-Clause",
                         titles: ["bsd 3-clause"],
                         phrases: [["redistribution and use in source and binary forms", "neither the name of"]]),
        LicenceSignature(identifier: "BSD-2-Clause",
                         titles: ["bsd 2-clause"],
                         phrases: [["redistribution and use in source and binary forms"]]),
        LicenceSignature(identifier: "ISC",
                         titles: ["isc license"],
                         phrases: [[
                             "permission to use, copy, modify",
                             "with or without fee is hereby granted",
                             "the above copyright notice and this permission notice appear in all copies"
                         ]]),
        LicenceSignature(identifier: "MIT",
                         titles: ["mit license"],
                         phrases: [[
                             "permission is hereby granted, free of charge, to any person obtaining a copy",
                             "the above copyright notice and this permission notice shall be included"
                         ]]),
        LicenceSignature(identifier: "Unlicense",
                         titles: ["the unlicense"],
                         phrases: [["this is free and unencumbered software released into the public domain"]])
    ]

    /// The SPDX identifier the header names.
    public let identifier: String
    /// Text that names the licence on the file's first non-blank line.
    public let titles: [String]
    /// Groups of phrases; an opening that holds every phrase of one group is this licence.
    public let phrases: [[String]]

    /// Whether `firstLine` names this licence or `opening` holds one of its phrase groups; both
    /// lowercased with whitespace collapsed.
    func matches(firstLine: String, opening: String) -> Bool {
        titles.contains { firstLine.contains($0) }
            || phrases.contains { group in group.allSatisfy { opening.contains($0) } }
    }
}
