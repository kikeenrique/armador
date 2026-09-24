//
//  SystemInfo.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Live hardware reads for the worker cap (`WorkerCap` holds the pure sizing logic) and for the
//  machine report (`MachineShape`). Performance cores via sysctl (falling back to all physical cores,
//  then 4 — the same chain as the shell `resolve_worker_flag`); memory via ProcessInfo. Everything
//  here is an in-process `sysctlbyname`/`ProcessInfo` read — never a shell-out, so `armador machine`
//  costs nothing worth measuring.
//
//  `sysctlbyname` is Darwin-only (it arrives through Foundation on Apple platforms, with no explicit
//  `import Darwin`, which is why an import audit cannot see it). The package must still COMPILE on
//  Linux, where the measures CI lane builds it, so the two sysctl readers return `nil` off Darwin and
//  the public properties take their existing fallbacks. Nothing that reads these values runs on Linux:
//  the worker cap and `armador machine` both exist to drive xcodebuild.
//

import Foundation

public enum SystemInfo {
    /// Performance cores (`hw.perflevel0.physicalcpu`), falling back to physical cores, then 4.
    public static var performanceCores: Int {
        sysctlInt("hw.perflevel0.physicalcpu") ?? sysctlInt("hw.physicalcpu") ?? 4
    }

    /// Physical cores (`hw.physicalcpu`) — performance and efficiency together; falls back to the
    /// active processor count.
    public static var physicalCores: Int {
        sysctlInt("hw.physicalcpu") ?? ProcessInfo.processInfo.activeProcessorCount
    }

    /// Hardware model identifier (`hw.model`), e.g. `Mac16,10`. `nil` when the read fails.
    public static var hardwareModel: String? {
        sysctlString("hw.model")
    }

    /// CPU brand string (`machdep.cpu.brand_string`), e.g. `Apple M4 Pro`. `nil` when the read fails.
    public static var cpuBrand: String? {
        sysctlString("machdep.cpu.brand_string")
    }

    public static var memoryBytes: Int64 {
        Int64(ProcessInfo.processInfo.physicalMemory)
    }

    private static func sysctlString(_ name: String) -> String? {
        #if canImport(Darwin)
            var size = 0
            guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else {
                return nil
            }
            var buffer = [CChar](repeating: 0, count: size)
            guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else {
                return nil
            }
            let value = String(cString: buffer).trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        #else
            return nil
        #endif
    }

    private static func sysctlInt(_ name: String) -> Int? {
        #if canImport(Darwin)
            var value: Int32 = 0
            var size = MemoryLayout<Int32>.size
            guard sysctlbyname(name, &value, &size, nil, 0) == 0, value > 0 else {
                return nil
            }
            return Int(value)
        #else
            return nil
        #endif
    }
}
