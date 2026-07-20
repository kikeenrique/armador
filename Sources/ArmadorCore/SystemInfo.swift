//
//  SystemInfo.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Live hardware reads for the worker cap (`WorkerCap` holds the pure sizing logic). Performance
//  cores via sysctl (falling back to all physical cores, then 4 — the same chain as the shell
//  `resolve_worker_flag`); memory via ProcessInfo.
//

import Foundation

public enum SystemInfo {
    /// Performance cores (`hw.perflevel0.physicalcpu`), falling back to physical cores, then 4.
    public static var performanceCores: Int {
        sysctlInt("hw.perflevel0.physicalcpu") ?? sysctlInt("hw.physicalcpu") ?? 4
    }

    public static var memoryBytes: Int64 {
        Int64(ProcessInfo.processInfo.physicalMemory)
    }

    private static func sysctlInt(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0, value > 0 else {
            return nil
        }
        return Int(value)
    }
}
