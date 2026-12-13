//
//  PlatformConditionParser.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// A recursive-descent parser over a compilation condition's characters (``PlatformCondition``):
/// `||` over `&&` over `!`, parentheses, and the terms ``PlatformCondition`` knows.
struct PlatformConditionParser {
    /// The condition as written, for error messages.
    let text: String
    private var characters: [Character]
    private var index = 0

    /// A parser over `text`, a trailing `//` comment dropped.
    init(text: String) {
        self.text = text
        let code = text.range(of: "//").map { String(text[..<$0.lowerBound]) } ?? text
        characters = Array(code)
    }

    /// The platforms the whole condition admits.
    mutating func parse() throws(PlatformConditionError) -> Set<Platform> {
        let result = try disjunction()
        skipSpaces()
        guard index == characters.count else {
            throw .unreadable(text)
        }
        return result
    }

    private mutating func disjunction() throws(PlatformConditionError) -> Set<Platform> {
        var result = try conjunction()
        while consume("||") {
            try result.formUnion(conjunction())
        }
        return result
    }

    private mutating func conjunction() throws(PlatformConditionError) -> Set<Platform> {
        var result = try unary()
        while consume("&&") {
            try result.formIntersection(unary())
        }
        return result
    }

    private mutating func unary() throws(PlatformConditionError) -> Set<Platform> {
        if consume("!") {
            return try PlatformCondition.all.subtracting(unary())
        }
        if consume("(") {
            let inner = try disjunction()
            guard consume(")") else {
                throw .unreadable(text)
            }
            return inner
        }
        return try atom()
    }

    private mutating func atom() throws(PlatformConditionError) -> Set<Platform> {
        let name = identifier()
        guard !name.isEmpty else {
            throw .unreadable(text)
        }
        guard consume("(") else {
            return try PlatformCondition.flag(name, in: text)
        }
        let argument = identifier()
        guard consume(")") else {
            throw .unreadable(text)
        }
        return try PlatformCondition.function(name, argument: argument, in: text)
    }

    private mutating func identifier() -> String {
        skipSpaces()
        var name = ""
        while index < characters.count,
              characters[index].isLetter || characters[index].isNumber || characters[index] == "_" {
            name.append(characters[index])
            index += 1
        }
        return name
    }

    private mutating func consume(_ token: String) -> Bool {
        skipSpaces()
        let tokenCharacters = Array(token)
        guard index + tokenCharacters.count <= characters.count,
              Array(characters[index ..< index + tokenCharacters.count]) == tokenCharacters else {
            return false
        }
        index += tokenCharacters.count
        return true
    }

    private mutating func skipSpaces() {
        while index < characters.count, characters[index].isWhitespace {
            index += 1
        }
    }
}
