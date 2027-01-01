//
//  CommandEchoRedaction.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The form in which armador shows a command it runs: in the `→ <command>` echo and in a
/// ``CommandError``'s description, both of which reach a terminal and a CI log.
///
/// Account values never appear there: the value of a signing-team build setting (`DEVELOPMENT_TEAM=…`)
/// and the value after an App Store Connect key option (`--api-key`, `--api-issuer`, `--p8-file-path`) read as
/// ``placeholder``, and the home folder at the start of a path reads as `~`. Only the shown text
/// changes; the program still receives every argument as given.
/// `specs/build-and-commands.md` § armador's `Shell`.
public enum CommandEchoRedaction {
    /// What a redacted value reads as — the spelling `PresignedURLRedaction` (in ArmadorCore) uses too.
    public static let placeholder = "[REDACTED]"

    /// The build settings whose value is redacted when an argument assigns one (`NAME=value`), matched
    /// on the whole name, so `MY_DEVELOPMENT_TEAM=…` is shown as given.
    public static let redactedSettings = ["DEVELOPMENT_TEAM", "TUIST_DEVELOPMENT_TEAM"]

    /// The options whose following argument is redacted: altool's key id and issuer id, and the path of
    /// the key file, whose name holds the key id.
    public static let redactedOptions = ["--api-key", "--api-issuer", "--p8-file-path"]

    /// This user's home folder, as the echo abbreviates it.
    public static var currentHome: String? {
        FileManager.default.homeDirectoryForCurrentUser.path
    }

    /// `executable` and `arguments` joined by spaces, as the echo prints them, with every redaction
    /// applied. `home` is the folder shown as `~`; `nil`, empty or `/` abbreviates nothing.
    public static func line(_ executable: String, _ arguments: [String], home: String? = currentHome) -> String {
        ([abbreviatingHome(in: executable, home: home)] + redacted(arguments, home: home)).joined(separator: " ")
    }

    /// `arguments` as shown: a redacted setting keeps its name, an option keeps itself and loses the
    /// value after it, and every argument has its home paths abbreviated.
    public static func redacted(_ arguments: [String], home: String? = currentHome) -> [String] {
        var shown: [String] = []
        var redactsNext = false
        for argument in arguments {
            if redactsNext {
                shown.append(placeholder)
                redactsNext = false
                continue
            }
            redactsNext = redactedOptions.contains(argument)
            if let equals = argument.firstIndex(of: "="), redactedSettings.contains(String(argument[..<equals])) {
                shown.append("\(argument[...equals])\(placeholder)")
            } else {
                shown.append(abbreviatingHome(in: argument, home: home))
            }
        }
        return shown
    }

    /// `text` with each occurrence of `home` that starts a path written as `~`: the occurrence opens
    /// `text` or follows a character that cannot be inside a path (`=`, `:`, a space, a quote), and is
    /// followed by `/` or ends `text`. So a sibling whose name only begins with the home folder's
    /// (`<home>2/…`) and a path that holds the home folder further in (`/private<home>/…`) stay as given.
    public static func abbreviatingHome(in text: String, home: String?) -> String {
        guard let home, !home.isEmpty, home != "/" else {
            return text
        }
        let folder = home.hasSuffix("/") ? String(home.dropLast()) : home
        var result = ""
        var rest = text[...]
        while let found = rest.range(of: folder) {
            let before = found.lowerBound == text.startIndex ? nil : text[text.index(before: found.lowerBound)]
            let after = found.upperBound == text.endIndex ? nil : text[found.upperBound]
            let startsPath = before.map { !isPathCharacter($0) } ?? true
            let endsFolder = after.map { $0 == "/" } ?? true
            result += rest[..<found.lowerBound]
            result += startsPath && endsFolder ? "~" : rest[found]
            rest = rest[found.upperBound...]
        }
        return result + rest
    }

    /// Whether `character` can sit inside a path, so a match that follows it is not where a path starts.
    static func isPathCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || "/._-~+@".contains(character)
    }
}
