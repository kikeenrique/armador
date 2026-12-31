//
//  GameCenterWriteError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A write armador could not make or carry on with, other than one App Store Connect refused.
public enum GameCenterWriteError: Error, Equatable, CustomStringConvertible {
    /// The id of the thing named is not known.
    case missingID(String)
    /// The value of the attribute named is not one App Store Connect's interface takes.
    case unusableValue(attribute: String, value: String)
    /// The picture file at a path no longer has the size it was checked with.
    case pictureChanged(path: String, planned: Int, found: Int)
    /// App Store Connect gave no usable instructions for sending a picture's bytes.
    case noUploadInstructions
    /// The host that takes the bytes answered with a status that is no success.
    case uploadRefused(status: Int)

    public var description: String {
        switch self {
        case let .missingID(name):
            "App Store Connect gave no id for \(name)"
        case let .unusableValue(attribute, value):
            "\(attribute) \(value) is not a value App Store Connect takes"
        case let .pictureChanged(path, planned, found):
            "the picture \(path) has \(found) bytes and had \(planned) when the bundle was checked"
        case .noUploadInstructions:
            "App Store Connect gave no usable instructions for sending the picture"
        case let .uploadRefused(status):
            "the host that takes the picture's bytes answered \(status)"
        }
    }
}
