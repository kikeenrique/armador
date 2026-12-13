//
//  ShowcaseScreenshot.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One state's screenshot as `xcresulttool export attachments` left it: the state name the flow gave
/// the attachment (`03-item-detail`) and the file the export wrote.
public struct ShowcaseScreenshot: Equatable, Sendable {
    /// `NN-state`, the attachment's name as the Showcase flow set it.
    public let state: String
    /// The exported file's name inside the export directory.
    public let exportedFileName: String

    /// The file name the capture run stores it under: `NN-state.png`.
    public var fileName: String {
        "\(state).png"
    }

    public init(state: String, exportedFileName: String) {
        self.state = state
        self.exportedFileName = exportedFileName
    }
}
