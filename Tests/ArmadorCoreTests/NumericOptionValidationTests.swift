//
//  NumericOptionValidationTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("Numeric option validation")
struct NumericOptionValidationTests {
    /// The eight numeric `armador test` options, in `--help` order.
    private static let flags = [
        "--slow-threshold",
        "--max-workers",
        "--default-allowance",
        "--max-allowance",
        "--inactivity-timeout",
        "--inactivity-build-timeout",
        "--inactivity-collector-timeout",
        "--wall-timeout"
    ]

    @Test("an unpassed option is accepted", arguments: flags)
    func unpassedIsAccepted(flag: String) {
        // Given/When: the flag was not passed at all, so its option is nil.
        let message = NumericOptionValidation.negativeValueMessage(flag: flag, value: nil)

        // Then: no refusal — the constant default applies, which is the whole point of the options
        // being optional.
        #expect(message == nil)
    }

    @Test("zero is accepted on every option", arguments: flags)
    func zeroIsAccepted(flag: String) {
        // Given/When: the documented `0`, which each option gives its own meaning (auto-size the
        // workers, omit an allowance flag, disarm one watchdog arm, omit the slow-tests table).
        let message = NumericOptionValidation.negativeValueMessage(flag: flag, value: 0)

        // Then: accepted. `0` is a deliberate mode and stays one; only a NEGATIVE is a typo.
        #expect(message == nil)
    }

    @Test("a negative value is refused on every option, naming the flag", arguments: flags)
    func negativeIsRefused(flag: String) {
        // Given/When: the `--flag=-1` spelling, the only one that ever reached validation (`--flag -1`
        // fails earlier, as a missing value).
        let message = NumericOptionValidation.negativeValueMessage(flag: flag, value: -1)

        // Then: a refusal naming the flag and echoing the value as typed, and pointing at the two
        // legitimate ways to get a non-default bound. Before this, `--max-workers=-1` silently dropped
        // the memory-aware cap and `--default-allowance=-5 --max-allowance=-5` silently produced
        // `-test-timeouts-enabled NO`, while the watchdog's own options quietly took their constants.
        #expect(message?.contains(flag) == true)
        #expect(message?.contains("(got -1)") == true, "the value echoes as typed, not as -1.0")
        #expect(message?.contains("must not be negative") == true)
    }

    @Test("a fractional negative echoes its own spelling")
    func fractionalNegativeEchoes() {
        // Given/When: a non-whole value, which only the seconds options can take.
        let message = NumericOptionValidation.negativeValueMessage(flag: "--slow-threshold", value: -0.5)

        // Then: it is echoed as written rather than rounded away.
        #expect(message?.contains("-0.5") == true)
    }

    @Test("the first refusal wins, in the order the options were given")
    func firstRefusalWins() {
        // Given: two negatives, the later flag first in value order but second in the list.
        let options: [(flag: String, value: Double?)] = [
            (flag: "--slow-threshold", value: 30),
            (flag: "--max-workers", value: -1),
            (flag: "--default-allowance", value: -5)
        ]

        // When: the list is checked.
        let message = NumericOptionValidation.firstNegativeValueMessage(options)

        // Then: the first offender is the one reported, so a person fixes the leftmost typo first.
        #expect(message?.contains("--max-workers") == true)
        #expect(message?.contains("--default-allowance") == false)
    }

    @Test("an all-valid list is accepted")
    func validListIsAccepted() {
        // Given/When: a realistic lane's options — a low worker cap, the two allowances off on purpose.
        let message = NumericOptionValidation.firstNegativeValueMessage([
            (flag: "--max-workers", value: 2),
            (flag: "--default-allowance", value: 0),
            (flag: "--wall-timeout", value: nil)
        ])

        // Then: nothing is refused.
        #expect(message == nil)
    }
}
