//
//  XcodeDerivedDataTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("XcodeDerivedData — a workspace's own DerivedData folders")
struct XcodeDerivedDataTests {
    /// An `info.plist` as Xcode writes it into a DerivedData folder.
    private func infoPlist(workspacePath: String) -> Data {
        Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>LastAccessedDate</key>
            <date>2026-01-01T00:00:00Z</date>
            <key>WorkspacePath</key>
            <string>\(workspacePath)</string>
        </dict>
        </plist>
        """.utf8)
    }

    @Test("the WorkspacePath of an info.plist is read; anything else yields nil")
    func readsWorkspacePath() {
        // Given/When/Then: a real plist names its workspace, a non-plist and a plist without the key do not.
        #expect(XcodeDerivedData.workspacePath(infoPlist: infoPlist(workspacePath: "/w/x/ExampleApp.xcworkspace"))
            == "/w/x/ExampleApp.xcworkspace")
        #expect(XcodeDerivedData.workspacePath(infoPlist: Data("not a plist".utf8)) == nil)
        let empty = Data(#"<?xml version="1.0"?><plist version="1.0"><dict/></plist>"#.utf8)
        #expect(XcodeDerivedData.workspacePath(infoPlist: empty) == nil)
    }

    @Test("only the folders whose plist names this workspace give a products directory")
    func matchesWorkspace() {
        // Given: this checkout's folder, a sibling checkout's, and one with an unreadable plist.
        let plists = [
            "/dd/ExampleApp-aaa": infoPlist(workspacePath: "/w/x/ExampleApp.xcworkspace"),
            "/dd/ExampleApp-bbb": infoPlist(workspacePath: "/w/x-other/ExampleApp.xcworkspace"),
            "/dd/ExampleApp-ccc": Data()
        ]
        // When: the products directories for this checkout's workspace are taken.
        let products = XcodeDerivedData.productsDirectories(for: "/w/x/ExampleApp.xcworkspace", infoPlists: plists)
        // Then: only this checkout's folder, with the trailing slash that bounds a prefix match.
        #expect(products == ["/dd/ExampleApp-aaa/Build/Products/"])
    }

    @Test("two spellings of the workspace path match")
    func standardizedMatch() {
        // Given: a plist that records the path with a trailing slash and a `.` component.
        let plists = ["/dd/ExampleApp-aaa": infoPlist(workspacePath: "/w/./x/ExampleApp.xcworkspace/")]
        // When/Then: it still matches the plain spelling.
        #expect(XcodeDerivedData.productsDirectories(for: "/w/x/ExampleApp.xcworkspace", infoPlists: plists)
            == ["/dd/ExampleApp-aaa/Build/Products/"])
    }

    @Test("a candidate folder is named after the workspace, and the default directory is under home")
    func candidatesAndDefault() {
        // Given/When/Then: `ExampleApp-<hash>` qualifies, other projects and the module cache do not.
        #expect(XcodeDerivedData.isCandidateFolder("ExampleApp-abcdef"))
        #expect(!XcodeDerivedData.isCandidateFolder("ModuleCache.noindex"))
        #expect(!XcodeDerivedData.isCandidateFolder("ExampleAppOther-abc"))
        #expect(XcodeDerivedData.defaultDirectory(home: "/home/u") == "/home/u/Library/Developer/Xcode/DerivedData")
    }
}
