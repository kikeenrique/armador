//
//  TCCAccessStatements.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The SQL `armador sim-grant-microphone --apply` runs on macOS 27, where the per-user privacy database
//  lives in a protected system container and is written as root (TC-123, a CI fix the owner authorized).
//  The row is the one GitHub's macOS 27 image writes in `configure-tccdb-macos-27.sh`
//  (actions/runner-images): an insert that names all 17 columns of the `access` table, with GitHub's
//  values. Two differences, both deliberate: `INSERT OR REPLACE` instead of `INSERT OR IGNORE`, so an
//  undecided or denied row becomes allowed; and `last_modified` / `last_reminded` are the time of the
//  write instead of GitHub's fixed 2019 stamp. TCC's on-disk layout is undocumented (Apple DTS), so this
//  statement may stop matching a future macOS; the read-back after the write is what says it worked.
//

import Foundation

public enum TCCAccessStatements {
    /// The 17 columns GitHub's macOS 27 insert names, in its order.
    public static let columns = [
        "service",
        "client",
        "client_type",
        "auth_value",
        "auth_reason",
        "auth_version",
        "csreq",
        "policy_id",
        "indirect_object_identifier_type",
        "indirect_object_identifier",
        "indirect_object_code_identity",
        "flags",
        "last_modified",
        "pid",
        "pid_version",
        "boot_uuid",
        "last_reminded"
    ]

    /// The microphone row for the simulator trampoline, as GitHub's macOS 27 image writes it into the
    /// per-user database: `'kTCCServiceMicrophone','com.apple.CoreSimulator.SimulatorTrampoline',0,2,0,1,
    /// NULL,NULL,NULL,'UNUSED',NULL,NULL,<time>,NULL,NULL,'UNUSED',<time>`.
    public static func microphoneGrant(now: Date) -> String {
        let time = Int(now.timeIntervalSince1970)
        let values = [
            quoted(MicrophoneGrantPlan.service),
            quoted(MicrophoneGrantPlan.client),
            "\(MicrophoneGrantPlan.clientType)",
            "\(MicrophoneGrantState.allowedAuthValue)",
            "0",
            "1",
            "NULL",
            "NULL",
            "NULL",
            "'UNUSED'",
            "NULL",
            "NULL",
            "\(time)",
            "NULL",
            "NULL",
            "'UNUSED'",
            "\(time)"
        ]
        return insert(values: values)
    }

    /// `text` as an SQL string literal: single quotes doubled, then wrapped in single quotes.
    public static func quoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "''") + "'"
    }

    /// `INSERT OR REPLACE INTO access (<the 17 columns>) VALUES (<values>);`. Internal: the microphone
    /// grant above is the only caller.
    static func insert(values: [String]) -> String {
        "INSERT OR REPLACE INTO access (\(columns.joined(separator: ", "))) VALUES (\(values.joined(separator: ", ")));"
    }
}
