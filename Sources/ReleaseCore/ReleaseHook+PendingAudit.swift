//
//  ReleaseHook+PendingAudit.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension ReleaseHook {
    /// The line a lone `armador archive` of `platform` ends with when the app defines the archive audit
    /// (`audit` non-nil): the audit has not run, how to run it, and that `release-all` runs it by itself.
    /// Nil when there is no audit, or when `release-all` runs the archive (`fromReleaseAll`), since it
    /// runs the audit straight after.
    public static func pendingAuditLine(platform: Platform, audit: ReleaseHook?, fromReleaseAll: Bool) -> String? {
        guard let audit, !fromReleaseAll else {
            return nil
        }
        return "⚠︎ \(audit.task) has not run on this archive: mise run \(audit.task) \(platform.rawValue) "
            + "(release-all runs it by itself)"
    }
}
