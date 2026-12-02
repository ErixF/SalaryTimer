//
//  TodaySummaryTests.swift
//  SalaryTimerTests
//
//  Created by Eric Feng on 12/2/26.
//

import Testing
@testable import SalaryTimer

/// "Earned today" for Siri: today's records plus the open session.
struct TodaySummaryTests {

    @Test func noRecordsIdle() {
        let summary = TodaySummary.make(recordTotals: [], sessionTotal: nil)
        #expect(summary.total == 0)
        #expect(summary.sessionTotal == nil)
    }

    @Test func recordsOnly() {
        #expect(TodaySummary.make(recordTotals: [10, 2.5], sessionTotal: nil).total == 12.5)
    }

    @Test func recordsPlusSession() {
        #expect(TodaySummary.make(recordTotals: [10], sessionTotal: 3.25).total == 13.25)
    }

    @Test func sessionOnly() {
        #expect(TodaySummary.make(recordTotals: [], sessionTotal: 4).total == 4)
    }
}
