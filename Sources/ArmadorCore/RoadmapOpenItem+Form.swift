//
//  RoadmapOpenItem+Form.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  An `owner` item is a decision when its headline ends with `?`, and then says what a yes changes, what it
//  costs and what is recommended; any other is an action the owner owes, and says which. A `blocked` item
//  says what it waits on and what is seen when it closes.
//

import Foundation

public extension RoadmapOpenItem {
    /// Whether the headline is a question, which makes an `owner` item a decision.
    var isQuestion: Bool {
        headline.hasSuffix("?")
    }

    /// The form the item must have, or `nil` when its state asks for none.
    var form: RoadmapItemForm? {
        switch state {
        case .owner:
            isQuestion ? .decision : .action
        case .blocked:
            .blocked
        case .ready,
             .ci,
             .device,
             .external,
             .kept,
             nil:
            nil
        }
    }

    /// What the item lacks of its ``form``, one text per missing thing; none for an item with no form.
    var formProblems: [String] {
        guard let form else {
            return []
        }
        let expected = form.labels
        let written = labelledLines.map(\.label).filter(expected.contains)
        var problems = expected.filter { !written.contains($0) }.map { "\(form.subject) needs `\($0.form)`" }
        if expected.count > 1, written != expected.filter(written.contains) {
            let order = expected.map { String($0.rawValue.dropLast()) }.joined(separator: ", ")
            problems.append("\(form.subject) needs its lines once each, in the order \(order)")
        }
        if form == .decision, let advice = labelledLines.first(where: { $0.label == .recommended }), !Self.answers(advice.text) {
            problems.append("`*\(RoadmapItemLabel.recommended.rawValue)*` must start with yes or no")
        }
        return problems
    }

    /// Whether the first word of `text` is yes or no, in any case.
    private static func answers(_ text: String) -> Bool {
        ["yes", "no"].contains(text.prefix(while: \.isLetter).lowercased())
    }
}
