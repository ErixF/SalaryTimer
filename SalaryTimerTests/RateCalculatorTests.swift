//
//  RateCalculatorTests.swift
//  SalaryTimerTests
//
//  Created by Eric Feng on 2026-12-02.
//

import Foundation
import Testing
@testable import SalaryTimer

/// Pins the rate math (Hourly, Monthly, deductions, blank fields, stored values) so refactors
/// can't change what existing users earn per second.
struct RateCalculatorTests {

    private func calculator(
        type: Int,
        hourly: String = "",
        monthly: String = "",
        hoursPerDay: String = "",
        daysPerMonth: String = "",
        deduction: String = ""
    ) -> RateCalculator {
        RateCalculator(
            incomeType: type,
            hourlyRateText: hourly,
            monthlyIncomeText: monthly,
            hoursPerDayText: hoursPerDay,
            daysPerMonthText: daysPerMonth,
            deductionText: deduction
        )
    }

    private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

    /// A throwaway defaults suite, so tests never touch the app's real settings.
    private func withDefaults(_ body: (UserDefaults) -> Void) {
        let name = "RateCalculatorTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        body(defaults)
        defaults.removePersistentDomain(forName: name)
    }

    // MARK: Hourly

    @Test func hourlyRate() {
        let rates = calculator(type: 0, hourly: "50")
        #expect(rates.grossHourly == 50)
        #expect(rates.netHourly == 50)
        #expect(isClose(rates.netPerSecond, 50.0 / 3600))
        #expect(rates.missingFields.isEmpty)
    }

    @Test func hourlyBlank() {
        let rates = calculator(type: 0)
        #expect(rates.missingFields == [.hourlyRate])
        #expect(rates.grossHourly == 0)
        #expect(rates.isIncomeSet == false)
    }

    @Test func hourlyIgnoresMonthlyFields() {
        let rates = calculator(type: 0, monthly: "4000", hoursPerDay: "8", daysPerMonth: "22")
        #expect(rates.missingFields == [.hourlyRate])
        #expect(rates.grossHourly == 0)
    }

    // MARK: Monthly

    @Test func monthlyRate() {
        let rates = calculator(type: 1, monthly: "4000", hoursPerDay: "8", daysPerMonth: "22")
        #expect(rates.monthlyHours == 176)
        #expect(isClose(rates.grossHourly, 4000.0 / 176))
        #expect(rates.missingFields.isEmpty)
    }

    @Test func monthlyMissingOrder() {
        #expect(calculator(type: 1).missingFields == [.monthlyIncome, .hoursPerDay, .daysPerMonth])
        let hoursBlank = calculator(type: 1, monthly: "4000", daysPerMonth: "22")
        #expect(hoursBlank.missingFields == [.hoursPerDay])
    }

    // MARK: Deductions

    @Test func deductionsBlankAndZero() {
        for text in ["", "0"] {
            let rates = calculator(type: 0, hourly: "60", deduction: text)
            #expect(rates.hasDeductions == false)
            #expect(rates.netHourly == 60)
        }
    }

    @Test func deductionsApplied() {
        let rates = calculator(type: 0, hourly: "60", deduction: "20")
        #expect(isClose(rates.netHourly, 48))
        #expect(isClose(rates.grossPerSecond, 60.0 / 3600))
        #expect(isClose(rates.netPerSecond, 48.0 / 3600))
    }

    @Test func deductionsClamped() {
        let over = calculator(type: 0, hourly: "60", deduction: "150")
        #expect(over.deduction == 100)
        #expect(over.netHourly == 0)
        #expect(calculator(type: 0, hourly: "60", deduction: "-5").deduction == 0)
        #expect(calculator(type: 0, hourly: "60", deduction: " 20 ").deduction == 20)
    }

    // MARK: Bad input

    @Test func garbageAndNegative() {
        for text in ["abc", "-10"] {
            let rates = calculator(type: 0, hourly: text)
            #expect(rates.hourlyRate == 0)
            #expect(rates.missingFields == [.hourlyRate])
        }
    }

    // MARK: Stored values (existing users)

    @Test func defaultsLegacyHourly() {
        withDefaults { defaults in
            defaults.set("28", forKey: ProfileKeys.hourlyRate)
            let rates = RateCalculator.fromDefaults(defaults)
            #expect(rates.incomeType == 0)
            #expect(rates.grossHourly == 28)
        }
    }

    @Test func defaultsLegacyMonthly() {
        withDefaults { defaults in
            defaults.set(1, forKey: ProfileKeys.incomeType)
            defaults.set("4000", forKey: ProfileKeys.monthlyIncome)
            defaults.set("8", forKey: ProfileKeys.hoursPerDay)
            defaults.set("22", forKey: ProfileKeys.daysPerMonth)
            let rates = RateCalculator.fromDefaults(defaults)
            #expect(isClose(rates.grossHourly, 4000.0 / 176))
        }
    }
}
