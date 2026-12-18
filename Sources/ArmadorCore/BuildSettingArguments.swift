//
//  BuildSettingArguments.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What `armador build` accepts after `--`: build settings only, each `KEY=VALUE`, appended to the
/// xcodebuild line (``BuildInvocation/buildSettings``).
///
/// A flag is refused, so no `-derivedDataPath` comes in this way, and so is a setting that moves the
/// build folder: the build stays where Xcode builds by default, the folder the products query reads
/// (`wow.md` § Commands, *Build where the tools build by default*).
public enum BuildSettingArguments {
    /// The settings that relocate the build's output or intermediates.
    public static let buildLocationSettings: Set = [
        "BUILD_DIR",
        "BUILD_ROOT",
        "CONFIGURATION_BUILD_DIR",
        "OBJROOT",
        "SYMROOT"
    ]

    /// The one line that refuses the first argument that is not an accepted build setting, or nil when
    /// every argument is one.
    public static func refusal(arguments: [String]) -> String? {
        for argument in arguments {
            guard let name = settingName(of: argument) else {
                return "`\(argument)` after -- is not a build setting: armador build passes through only KEY=VALUE"
            }
            if buildLocationSettings.contains(name) {
                return "`\(argument)` after -- moves the build folder: armador build builds where Xcode builds by default"
            }
        }
        return nil
    }

    /// The setting's name when `argument` reads `KEY=VALUE`, with a name of ASCII letters, digits and
    /// underscores that does not start with a digit; nil otherwise. The value may be empty.
    static func settingName(of argument: String) -> String? {
        guard let equals = argument.firstIndex(of: "=") else {
            return nil
        }
        let name = argument[..<equals]
        guard let first = name.first, !first.isNumber,
              name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }) else {
            return nil
        }
        return String(name)
    }
}
