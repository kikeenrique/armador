//
//  RoadmapOpenItem+Owner.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  An `owner` item is a decision when its headline ends with `?`, and then says what a yes changes, what it
//  costs and what is recommended; any other is an action the owner owes, and says which.
//

import Foundation

public extension RoadmapOpenItem {
    /// Whether the headline is a question, which makes an `owner` item a decision.
    var isQuestion: Bool {
        headline.hasSuffix("?")
    }

    /// What an `owner` item lacks, one text per missing thing; none for an item in any other state.
    var ownerProblems: [String] {
        guard state == .owner else {
            return []
        }
        let kind = isQuestion ? "owner question" : "owner item that is no question"
        let expected = isQuestion ? RoadmapOwnerLabel.decision : RoadmapOwnerLabel.action
        let written = ownerLines.map(\.label).filter(expected.contains)
        var problems = expected.filter { !written.contains($0) }.map { "\(kind) needs `\($0.form)`" }
        if isQuestion, written != expected.filter(written.contains) {
            let order = expected.map { String($0.rawValue.dropLast()) }.joined(separator: ", ")
            problems.append("\(kind) needs its lines once each, in the order \(order)")
        }
        if isQuestion, let advice = ownerLines.first(where: { $0.label == .recommended }), !Self.answers(advice.text) {
            problems.append("`*\(RoadmapOwnerLabel.recommended.rawValue)*` must start with yes or no")
        }
        return problems
    }

    /// Whether the first word of `text` is yes or no, in any case.
    private static func answers(_ text: String) -> Bool {
        ["yes", "no"].contains(text.prefix(while: \.isLetter).lowercased())
    }
}
