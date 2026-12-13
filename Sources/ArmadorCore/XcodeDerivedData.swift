//
//  XcodeDerivedData.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Finds a workspace's own folders in Xcode's DerivedData directory.
///
/// Xcode names each folder `<workspace name>-<hash>` and records the workspace it belongs to in the
/// folder's `info.plist` (`WorkspacePath`), so two checkouts of this repository each have their own
/// `<workspace name>-<hash>` folder and only the plist tells them apart.
public enum XcodeDerivedData {
    /// Xcode's default DerivedData directory under `home`; no lane passes `-derivedDataPath` to a test
    /// run, so every test product lives there.
    public static func defaultDirectory(home: String) -> String {
        (home as NSString).appendingPathComponent("Library/Developer/Xcode/DerivedData")
    }

    /// Whether a DerivedData folder name can belong to the workspace `<workspaceName>.xcworkspace`,
    /// the app's by default.
    public static func isCandidateFolder(_ name: String, workspaceName: String = AppIdentity.name) -> Bool {
        name.hasPrefix(workspaceName + "-")
    }

    /// The `WorkspacePath` a folder's `info.plist` records, or nil when the data is no property list or
    /// carries no such string.
    public static func workspacePath(infoPlist data: Data) -> String? {
        let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        guard let dictionary = plist as? [String: Any], let path = dictionary["WorkspacePath"] as? String else {
            return nil
        }
        return path
    }

    /// The build-products directories (`<folder>/Build/Products/`, with the trailing slash) of the
    /// folders whose `info.plist` names `workspacePath`, sorted. `infoPlists` maps a folder's absolute
    /// path to its `info.plist` data; a folder without one is simply absent from it.
    public static func productsDirectories(for workspacePath: String, infoPlists: [String: Data]) -> [String] {
        let wanted = standardized(workspacePath)
        return infoPlists
            .filter { _, data in Self.workspacePath(infoPlist: data).map(Self.standardized) == wanted }
            .map { folder, _ in Self.standardized(folder) + "/Build/Products/" }
            .sorted()
    }

    /// `path` with `.` / `..` resolved and no trailing slash, so two spellings of one path compare equal.
    public static func standardized(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.path
    }
}
