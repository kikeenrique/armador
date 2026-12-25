//
//  ReleaseHook+PendingAudit.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension ReleaseHook {
    /// The line a lone `armador archive` of `platform` ends with. When the app defines the archive audit
    /// (`audit` non-nil): it has not run, how to run it, and that `release-all` runs it by itself; else
    /// that the app defines none. Nil when `release-all` runs the archive (`fromReleaseAll`), since it
    /// runs the audit straight after and says what became of it.
    public static func pendingAuditLine(platform: Platform, audit: ReleaseHook?, fromReleaseAll: Bool) -> String? {
        guard !fromReleaseAll else {
            return nil
        }
        guard let audit else {
            return outcomeLine(task: archiveAuditTask, outcome: .undefined, platform: platform)
        }
        return "⚠︎ \(audit.task) has not run on this archive: mise run \(audit.task) \(platform.rawValue) "
            + "(release-all runs it by itself)"
    }
}
