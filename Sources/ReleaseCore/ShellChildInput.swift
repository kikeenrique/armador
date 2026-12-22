//
//  ShellChildInput.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  swift-subprocess's own `.sequence` and `.data` inputs throw when the child has closed its stdin, and
//  that error replaces the child's exit code and output. Here the writing only stops, so the child runs to
//  its own end and is judged by how it ended, as a shell does.
//

import Foundation
import Subprocess

/// Bytes this process writes to a child's stdin, until they end or the child stops reading.
struct ShellChildInput: InputProtocol {
    /// The bytes, in order.
    let chunks: AsyncStream<Data>
    /// Called once if the child stopped reading before `chunks` ended.
    let onClosedEarly: (@Sendable () async -> Void)?

    func write(with writer: StandardInputWriter) async throws {
        for await chunk in chunks {
            guard try await accepts(chunk, writer) else {
                await onClosedEarly?()
                return
            }
        }
    }

    /// Whether the child's stdin took the whole of `chunk`. A closed stdin is a broken pipe while the child
    /// lives, and a short write once swift-subprocess has seen it exit.
    private func accepts(_ chunk: Data, _ writer: StandardInputWriter) async throws -> Bool {
        do {
            return try await writer.write(chunk) == chunk.count
        } catch {
            guard error.underlyingError == .brokenPipe else {
                throw error
            }
            return false
        }
    }
}

extension ShellChildInput {
    /// `data` as a child's whole input. A child that does not read all of it is no failure, as with a file
    /// redirected to its stdin.
    init(_ data: Data) {
        let (chunks, continuation) = AsyncStream<Data>.makeStream()
        continuation.yield(data)
        continuation.finish()
        self.init(chunks: chunks, onClosedEarly: nil)
    }
}
