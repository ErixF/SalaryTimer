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
        biweekly: String = "",
        daysPerBiweekly: String = "",
        weekly: String = "",
        daysPerWeek: String = "",
        annual: String = "",
        daysPerYear: String = "",
        deduction: String = ""
    ) -> RateCalculator {
        RateCalculator(
            incomeType: type,
            hourlyRateText: hourly,
            monthlyIncomeText: monthly,
            hoursPerDayText: hoursPerDay,
            daysPerMonthText: daysPerMonth,
            biweeklyIncomeText: biweekly,
            daysPerBiweeklyText: daysPerBiweekly,
            weeklyIncomeText: weekly,
            daysPerWeekText: daysPerWeek,
            annualIncomeText: annual,
            daysPerYearText: daysPerYear,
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
        #expect(rates.periodHours == 176)
        #expect(isClose(rates.grossHourly, 4000.0 / 176))
        #expect(rates.missingFields.isEmpty)
    }

    @Test func monthlyMissingOrder() {
        #expect(calculator(type: 1).missingFields == [.monthlyIncome, .hoursPerDay, .daysPerMonth])
        let hoursBlank = calculator(type: 1, monthly: "4000", daysPerMonth: "22")
        #expect(hoursBlank.missingFields == [.hoursPerDay])
    }

    @Test func monthlyIgnoresBiweeklyFields() {
        let rates = calculator(
            type: 1, monthly: "4000", hoursPerDay: "8", daysPerMonth: "22",
            biweekly: "9999", daysPerBiweekly: "3"
        )
        #expect(isClose(rates.grossHourly, 4000.0 / 176))
    }

    // MARK: Bi-weekly

    @Test func payTypeRawValuesAreStable() {
        #expect(PayType.hourly.rawValue == 0)
        #expect(PayType.monthly.rawValue == 1)
        #expect(PayType.biweekly.rawValue == 2)
        #expect(PayType.weekly.rawValue == 3)
        #expect(PayType.annual.rawValue == 4)
        #expect(PayType(stored: 7) == .hourly)
        #expect(PayType(stored: 9) == .hourly)
        #expect(PayType.displayOrder == [.hourly, .weekly, .biweekly, .monthly, .annual])
    }

    @Test func biweeklyRate() {
        let rates = calculator(type: 2, hoursPerDay: "8", biweekly: "3200", daysPerBiweekly: "10")
        #expect(rates.periodHours == 80)
        #expect(rates.grossHourly == 40)
        #expect(isClose(rates.netPerSecond, 40.0 / 3600))
        #expect(rates.missingFields.isEmpty)
    }

    @Test func biweeklyWithDeductions() {
        let rates = calculator(type: 2, hoursPerDay: "8", biweekly: "3200", daysPerBiweekly: "10", deduction: "20")
        #expect(isClose(rates.netHourly, 32))
        #expect(isClose(rates.netPerSecond, 32.0 / 3600))
    }

    @Test func biweeklyPartTime() {
        let rates = calculator(type: 2, hoursPerDay: "6", biweekly: "1920", daysPerBiweekly: "8")
        #expect(rates.grossHourly == 40)
    }

    @Test func biweeklyMissingOrder() {
        #expect(calculator(type: 2).missingFields == [.biweeklyIncome, .hoursPerDay, .daysPerBiweekly])
    }

    @Test func biweeklyIgnoresMonthlyFields() {
        let rates = calculator(type: 2, monthly: "4000", hoursPerDay: "8", daysPerMonth: "22")
        #expect(rates.missingFields == [.biweeklyIncome, .daysPerBiweekly])
        #expect(rates.grossHourly == 0)
    }

    @Test func unknownTypeIsHourly() {
        #expect(calculator(type: 7, hourly: "50").grossHourly == 50)
        #expect(calculator(type: 7).missingFields == [.hourlyRate])
    }

    // MARK: Weekly and Annual

    @Test func weeklyRate() {
        let rates = calculator(type: 3, hoursPerDay: "8", weekly: "1600", daysPerWeek: "5")
        #expect(rates.periodHours == 40)
        #expect(rates.grossHourly == 40)
        #expect(isClose(rates.netPerSecond, 40.0 / 3600))
        #expect(rates.missingFields.isEmpty)
    }

    @Test func weeklyWithDeductions() {
        let rates = calculator(type: 3, hoursPerDay: "8", weekly: "1600", daysPerWeek: "5", deduction: "20")
        #expect(isClose(rates.netHourly, 32))
    }

    @Test func weeklyMissingOrder() {
        #expect(calculator(type: 3).missingFields == [.weeklyIncome, .hoursPerDay, .daysPerWeek])
    }

    @Test func annualRate() {
        let rates = calculator(type: 4, hoursPerDay: "8", annual: "83200", daysPerYear: "260")
        #expect(rates.periodHours == 2080)
        #expect(rates.grossHourly == 40)
        #expect(rates.missingFields.isEmpty)
    }

    @Test func annualFewerDays() {
        let rates = calculator(type: 4, hoursPerDay: "8", annual: "83200", daysPerYear: "235")
        #expect(isClose(rates.grossHourly, 83200.0 / 1880))
    }

    @Test func annualMissingOrder() {
        #expect(calculator(type: 4).missingFields == [.annualIncome, .hoursPerDay, .daysPerYear])
    }

    @Test func typesIgnoreEachOthersFields() {
        let weekly = calculator(
            type: 3, monthly: "4000", hoursPerDay: "8", daysPerMonth: "22",
            biweekly: "3200", daysPerBiweekly: "10", annual: "83200", daysPerYear: "260"
        )
        #expect(weekly.missingFields == [.weeklyIncome, .daysPerWeek])
        #expect(weekly.grossHourly == 0)
        let annual = calculator(type: 4, hoursPerDay: "8", weekly: "1600", daysPerWeek: "5")
        #expect(annual.missingFields == [.annualIncome, .daysPerYear])
        #expect(annual.grossHourly == 0)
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

    @Test func defaultsBiweekly() {
        withDefaults { defaults in
            defaults.set(2, forKey: ProfileKeys.incomeType)
            defaults.set("3200", forKey: ProfileKeys.biweeklyIncome)
            defaults.set("8", forKey: ProfileKeys.hoursPerDay)
            defaults.set("10", forKey: ProfileKeys.daysPerBiweekly)
            let rates = RateCalculator.fromDefaults(defaults)
            #expect(rates.payType == .biweekly)
            #expect(rates.grossHourly == 40)
        }
    }

    @Test func defaultsWeeklyAndAnnual() {
        withDefaults { defaults in
            defaults.set(3, forKey: ProfileKeys.incomeType)
            defaults.set("1600", forKey: ProfileKeys.weeklyIncome)
            defaults.set("8", forKey: ProfileKeys.hoursPerDay)
            defaults.set("5", forKey: ProfileKeys.daysPerWeek)
            #expect(RateCalculator.fromDefaults(defaults).grossHourly == 40)

            defaults.set(4, forKey: ProfileKeys.incomeType)
            defaults.set("83200", forKey: ProfileKeys.annualIncome)
            defaults.set("260", forKey: ProfileKeys.daysPerYear)
            #expect(RateCalculator.fromDefaults(defaults).grossHourly == 40)
        }
    }
}
