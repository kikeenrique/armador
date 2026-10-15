//
//  MarkdownSpanKind.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// The inline span kinds `markdown-check` follows across line ends.
enum MarkdownSpanKind: String {
    case code
    case bold
    case italic
    case strikethrough

    /// Lower reports first when several spans are open at the same line end.
    var priority: Int {
        switch self {
        case .code:
            0
        case .bold:
            1
        case .italic:
            2
        case .strikethrough:
            3
        }
    }
}
