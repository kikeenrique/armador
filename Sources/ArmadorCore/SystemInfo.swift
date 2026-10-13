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
            return decodeSysctlString(buffer)
        #else
            return nil
        #endif
    }

    /// The pure half of ``sysctlString(_:)``: turns a `sysctlbyname` byte buffer into a trimmed string,
    /// or `nil` when there is nothing left after trimming.
    ///
    /// `sysctlbyname` writes a **NUL-terminated** C string and reports a `size` that includes that
    /// terminator (and, for some keys, trailing slack), so the buffer is truncated at the first NUL
    /// before decoding — `prefix(while:)` is that truncation. `String.init(cString: [CChar])` did it
    /// itself, but Swift 6.4 deprecates the whole C-string family: it points at
    /// `String(decoding: array, as: UTF8.self)` "after truncating the null termination", and
    /// `String(validatingCString:)` at `String(validating: array, as: UTF8.self)`. Neither of those is
    /// what this ends up calling, for two reasons that only bite here:
    ///
    /// - SwiftLint's `optional_data_string_conversion` (a default rule, enabled under this repo's
    ///   `.swiftlint.yml`, which the style check runs with `--strict`) rejects the
    ///   lossy `String(decoding:as:)` and names `String(bytes:encoding:)` as the failable replacement;
    /// - `String(validating:as:)` is macOS 15+, and Armador's deployment target is macOS 14.
    ///
    /// `String(bytes:encoding:)` satisfies both, is not deprecated, and is failable — so a sysctl reply
    /// that is not valid UTF-8 reads as "no value" (the callers fall back to `"unknown"`) instead of as
    /// replacement characters. It does *not* treat an embedded NUL as a terminator, which is exactly
    /// why the truncation above is the caller's job now.
    ///
    /// Unlike the two readers it sits OUTSIDE the Darwin gate: it touches no sysctl, only Foundation's
    /// `String(bytes:encoding:)`, which Linux's Foundation provides too, so it compiles on both
    /// (`mise run armador-linux` is the check). Only its caller is Darwin-only.
    ///
    /// Internal rather than private so `SystemInfoTests` can exercise the decode on fixed buffers; the
    /// live `sysctlbyname` read stays private.
    static func decodeSysctlString(_ buffer: [CChar]) -> String? {
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        guard let decoded = String(bytes: bytes, encoding: .utf8) else {
            return nil
        }
        let value = decoded.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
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
