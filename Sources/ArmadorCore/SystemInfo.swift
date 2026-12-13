//
//  SystemInfo.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Live, in-process hardware reads for ``WorkerCap`` and ``MachineShape`` — `sysctlbyname` and
/// `ProcessInfo`, never a shell-out.
///
/// `sysctlbyname` is Darwin-only and arrives through Foundation with no `import Darwin`, so the two
/// sysctl readers return `nil` off Darwin and the package still compiles on Linux
/// (`reference/gotchas.md` § armador must compile on Linux). Nothing reads these values there.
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
    /// `sysctlbyname` writes a NUL-terminated string and its `size` counts the terminator (and, for
    /// some keys, slack), so the buffer is cut at the first NUL here: `String(bytes:encoding:)` does not
    /// stop at one. That initializer is the one that is not deprecated (the C-string family is), passes
    /// SwiftLint's `optional_data_string_conversion`, and exists on macOS 14; it is failable, so a reply
    /// that is not UTF-8 reads as no value. It needs no Darwin gate.
    ///
    /// Internal so `SystemInfoTests` can feed it fixed buffers.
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
