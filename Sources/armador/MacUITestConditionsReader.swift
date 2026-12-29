//
//  MacUITestConditionsReader.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Reads `MacUITestConditions` from this Mac: the console user from SystemConfiguration, the session
//  and the displays from Core Graphics. Darwin-only; on Linux, where no macOS UI run exists, it reads
//  nothing (specs/build-and-commands.md § Tests, *The macOS UI preflight*).
//

import ArmadorCore
import Foundation
#if os(macOS)
    import CoreGraphics
    import SystemConfiguration
#endif

enum MacUITestConditionsReader {
    /// The session dictionary's screen-lock flag. Apple documents no such key — only the ones under
    /// "Window Server Session Properties". A locked session carries it and an unlocked one omits it, so
    /// the verdict reads its absence as unlocked.
    static let screenLockedKey = "CGSSessionScreenIsLocked"

    /// This Mac's conditions now, or `nil` on a platform without a window server.
    static func read() -> MacUITestConditions? {
        #if os(macOS)
            let session = CGSessionCopyCurrentDictionary() as? [String: Any]
            let consoleUser = SCDynamicStoreCopyConsoleUser(nil, nil, nil) as String?
            let displays = onlineDisplays()
            return MacUITestConditions(userName: NSUserName(),
                                       consoleUserName: consoleUser,
                                       hasGUISession: session != nil,
                                       sessionOnConsole: session?[kCGSessionOnConsoleKey] as? Bool,
                                       screenLocked: session?[screenLockedKey] as? Bool,
                                       onlineDisplays: displays.count,
                                       awakeDisplays: displays.filter { CGDisplayIsAsleep($0) == 0 }.count,
                                       mainDisplayScale: mainDisplayScale())
        #else
            return nil
        #endif
    }

    #if os(macOS)
        /// Every display with framebuffer hardware connected — active, mirrored or asleep.
        static func onlineDisplays() -> [CGDirectDisplayID] {
            var count: UInt32 = 0
            guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else {
                return []
            }
            var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
            guard CGGetOnlineDisplayList(count, &displays, &count) == .success else {
                return []
            }
            return Array(displays.prefix(Int(count)))
        }

        /// The main display's scale in its current mode, or `nil` when it has no mode to read.
        static func mainDisplayScale() -> Double? {
            CGDisplayCopyDisplayMode(CGMainDisplayID()).flatMap {
                MacUITestConditions.displayScale(points: $0.width, pixels: $0.pixelWidth)
            }
        }
    #endif
}
