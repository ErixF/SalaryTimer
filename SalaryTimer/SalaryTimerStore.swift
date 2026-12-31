//
//  SalaryTimerStore.swift
//  SalaryTimer
//
//  Created by Eric Feng on 10/30/26.
//

import Foundation
import SwiftData
import ActivityKit
import Observation

// `MeterState` lives in Shared/MeterControl.swift (the Lock Screen intents use it too).

// MARK: - Rate math

/// How the user is paid. Raw values are stored in `profile.incomeType` — never renumber.
enum PayType: Int, CaseIterable {
    case hourly = 0
    case monthly = 1
    case biweekly = 2
    case weekly = 3
    case annual = 4

    /// Order shown in onboarding and the Settings picker (shortest period first).
    static let displayOrder: [PayType] = [.hourly, .weekly, .biweekly, .monthly, .annual]

    /// Unknown stored values (from a future version) fall back to Hourly.
    init(stored: Int) { self = PayType(rawValue: stored) ?? .hourly }

    var title: String {
        switch self {
        case .hourly: "Hourly"
        case .monthly: "Monthly"
        case .biweekly: "Bi-weekly"
        case .weekly: "Weekly"
        case .annual: "Annual"
        }
    }

    /// Default workdays per pay period, prefilled in onboarding. `nil` for Hourly.
    var defaultDaysPerPeriod: String? {
        switch self {
        case .hourly: nil
        case .monthly: "22"
        case .biweekly: "10"
        case .weekly: "5"
        case .annual: "260"
        }
    }
}

/// Pure rate math shared by the Meter, Settings and onboarding. Hourly uses the rate as typed;
/// Weekly, Bi-weekly, Monthly and Annual divide the period's pay by hours/day × workdays in
/// that period.
struct RateCalculator {
    var incomeType: Int
    var hourlyRate: Double
    var monthlyIncome: Double
    var hoursPerDay: Double
    var daysPerMonth: Double
    var biweeklyIncome: Double
    var daysPerBiweekly: Double
    var weeklyIncome: Double
    var daysPerWeek: Double
    var annualIncome: Double
    var daysPerYear: Double
    /// `nil` when the Deductions field is blank.
    var deductionPercent: Double?

    init(
        incomeType: Int,
        hourlyRateText: String,
        monthlyIncomeText: String,
        hoursPerDayText: String,
        daysPerMonthText: String,
        biweeklyIncomeText: String,
        daysPerBiweeklyText: String,
        weeklyIncomeText: String,
        daysPerWeekText: String,
        annualIncomeText: String,
        daysPerYearText: String,
        deductionText: String
    ) {
        self.incomeType = incomeType
        self.hourlyRate = max(0, Double(hourlyRateText) ?? 0)
        self.monthlyIncome = max(0, Double(monthlyIncomeText) ?? 0)
        self.hoursPerDay = max(0, Double(hoursPerDayText) ?? 0)
        self.daysPerMonth = max(0, Double(daysPerMonthText) ?? 0)
        self.biweeklyIncome = max(0, Double(biweeklyIncomeText) ?? 0)
        self.daysPerBiweekly = max(0, Double(daysPerBiweeklyText) ?? 0)
        self.weeklyIncome = max(0, Double(weeklyIncomeText) ?? 0)
        self.daysPerWeek = max(0, Double(daysPerWeekText) ?? 0)
        self.annualIncome = max(0, Double(annualIncomeText) ?? 0)
        self.daysPerYear = max(0, Double(daysPerYearText) ?? 0)
        self.deductionPercent = Double(deductionText.trimmingCharacters(in: .whitespaces))
    }

    /// Reads the values Settings stores in `@AppStorage`.
    static func fromDefaults(_ defaults: UserDefaults = .standard) -> RateCalculator {
        RateCalculator(
            incomeType: defaults.integer(forKey: ProfileKeys.incomeType),
            hourlyRateText: defaults.string(forKey: ProfileKeys.hourlyRate) ?? "",
            monthlyIncomeText: defaults.string(forKey: ProfileKeys.monthlyIncome) ?? "",
            hoursPerDayText: defaults.string(forKey: ProfileKeys.hoursPerDay) ?? "",
            daysPerMonthText: defaults.string(forKey: ProfileKeys.daysPerMonth) ?? "",
            biweeklyIncomeText: defaults.string(forKey: ProfileKeys.biweeklyIncome) ?? "",
            daysPerBiweeklyText: defaults.string(forKey: ProfileKeys.daysPerBiweekly) ?? "",
            weeklyIncomeText: defaults.string(forKey: ProfileKeys.weeklyIncome) ?? "",
            daysPerWeekText: defaults.string(forKey: ProfileKeys.daysPerWeek) ?? "",
            annualIncomeText: defaults.string(forKey: ProfileKeys.annualIncome) ?? "",
            daysPerYearText: defaults.string(forKey: ProfileKeys.daysPerYear) ?? "",
            deductionText: defaults.string(forKey: ProfileKeys.taxRate) ?? ""
        )
    }

    var payType: PayType { PayType(stored: incomeType) }

    /// Blank or 0% both mean no deductions (the gross rate).
    var hasDeductions: Bool { (deductionPercent ?? 0) > 0 }

    /// Income fields that are blank or zero for the selected income type.
    enum MissingIncomeField: CaseIterable {
        case hourlyRate, weeklyIncome, biweeklyIncome, monthlyIncome, annualIncome
        case hoursPerDay, daysPerWeek, daysPerBiweekly, daysPerMonth, daysPerYear

        /// Matches the row titles on the Settings Income page.
        var title: String {
            switch self {
            case .hourlyRate: "Hourly Rate"
            case .monthlyIncome: "Monthly Income"
            case .biweeklyIncome: "Bi-weekly Pay"
            case .hoursPerDay: "Hours / Day"
            case .daysPerMonth: "Days / Month"
            case .daysPerBiweekly: "Days / 2 Weeks"
            case .weeklyIncome: "Weekly Pay"
            case .annualIncome: "Annual Salary"
            case .daysPerWeek: "Days / Week"
            case .daysPerYear: "Days / Year"
            }
        }
    }

    /// Empty when the income is complete and the meter can earn.
    var missingFields: [MissingIncomeField] {
        var missing: [MissingIncomeField] = []
        switch payType {
        case .hourly:
            if hourlyRate <= 0 { missing.append(.hourlyRate) }
        case .monthly:
            if monthlyIncome <= 0 { missing.append(.monthlyIncome) }
            if hoursPerDay <= 0 { missing.append(.hoursPerDay) }
            if daysPerMonth <= 0 { missing.append(.daysPerMonth) }
        case .biweekly:
            if biweeklyIncome <= 0 { missing.append(.biweeklyIncome) }
            if hoursPerDay <= 0 { missing.append(.hoursPerDay) }
            if daysPerBiweekly <= 0 { missing.append(.daysPerBiweekly) }
        case .weekly:
            if weeklyIncome <= 0 { missing.append(.weeklyIncome) }
            if hoursPerDay <= 0 { missing.append(.hoursPerDay) }
            if daysPerWeek <= 0 { missing.append(.daysPerWeek) }
        case .annual:
            if annualIncome <= 0 { missing.append(.annualIncome) }
            if hoursPerDay <= 0 { missing.append(.hoursPerDay) }
            if daysPerYear <= 0 { missing.append(.daysPerYear) }
        }
        return missing
    }

    var isIncomeSet: Bool { missingFields.isEmpty }

    /// Deduction clamped to 0–100%. Blank counts as 0%.
    var deduction: Double { min(100, max(0, deductionPercent ?? 0)) }

    /// The pay for one period (week, two weeks, month or year); 0 for Hourly.
    var periodIncome: Double {
        switch payType {
        case .hourly: 0
        case .monthly: monthlyIncome
        case .biweekly: biweeklyIncome
        case .weekly: weeklyIncome
        case .annual: annualIncome
        }
    }

    /// Workdays in one pay period; 0 for Hourly.
    var daysPerPeriod: Double {
        switch payType {
        case .hourly: 0
        case .monthly: daysPerMonth
        case .biweekly: daysPerBiweekly
        case .weekly: daysPerWeek
        case .annual: daysPerYear
        }
    }

    /// Hours in one pay period (hours/day × days).
    var periodHours: Double { hoursPerDay * daysPerPeriod }

    var grossHourly: Double {
        if payType == .hourly { return hourlyRate }
        return periodHours > 0 ? periodIncome / periodHours : 0
    }

    var netHourly: Double { grossHourly * (1 - deduction / 100) }
    var grossPerSecond: Double { grossHourly / 3600 }
    var netPerSecond: Double { netHourly / 3600 }
}

enum ProfileKeys {
    static let incomeType = "profile.incomeType"
    static let hourlyRate = "profile.hourlyRate"
    static let monthlyIncome = "profile.monthlyIncome"
    static let taxRate = "profile.taxRate"
    static let hoursPerDay = "profile.hoursPerDay"
    static let daysPerMonth = "profile.daysPerMonth"
    /// Bi-weekly pay, as typed.
    static let biweeklyIncome = "profile.biweeklyIncome"
    /// Workdays per two-week pay period.
    static let daysPerBiweekly = "profile.daysPerBiweekly"
    /// Weekly pay, as typed.
    static let weeklyIncome = "profile.weeklyIncome"
    /// Workdays per week.
    static let daysPerWeek = "profile.daysPerWeek"
    /// Annual salary, as typed.
    static let annualIncome = "profile.annualIncome"
    /// Workdays per year.
    static let daysPerYear = "profile.daysPerYear"
    static let currencySymbol = "profile.currencySymbol"
    static let sessionGoal = "profile.sessionGoal"
    /// iPhone Duo "Alternative Look": Settings as a sheet on wide screens and the combined Home.
    static let alternativeLook = "display.alternativeLook"
    /// Phone landscape (and Duo outer landscape) shows only the amount and time.
    static let superMinimalLandscape = "display.superMinimalLandscape"
    /// Set after the first archive; hides the first-use hint for good.
    static let hasArchived = "meter.hasArchived"
    /// Set when the user first confirms Stop & Archive; later taps archive right away (Undo covers mistakes).
    static let hasConfirmedStop = "meter.hasConfirmedStop"
    /// Set once the first-launch Welcome sheet has been dismissed; Reset App clears it.
    static let hasSeenWelcome = "onboarding.hasSeenWelcome"
}

/// Optional per-session earnings goal from Profile. Blank or zero means no goal.
enum SessionGoal {
    static func amount(from text: String) -> Double? {
        guard let value = Double(text.trimmingCharacters(in: .whitespaces)), value > 0 else { return nil }
        return value
    }

    static func current(_ defaults: UserDefaults = .standard) -> Double? {
        amount(from: defaults.string(forKey: ProfileKeys.sessionGoal) ?? "")
    }
}

// MARK: - Store

/// Owns the meter session. A session is a series of segments (one per Start/Resume);
/// each pause locks in that segment's time and money, so a rate edited while paused
/// only applies from the next Resume. Everything is derived from timestamps and
/// persisted, so the session survives backgrounding and app termination.
@MainActor
@Observable
final class SalaryTimerStore {
    private(set) var state: MeterState = .idle
    private(set) var sessionStartDate: Date?
    private(set) var segmentStartDate: Date?
    private(set) var lockedDuration: TimeInterval = 0
    private(set) var lockedNet: Double = 0
    private(set) var lockedGross: Double = 0
    /// Rates captured when the current segment began. Profile is locked while running.
    private(set) var segmentNetPerSecond: Double = 0
    private(set) var segmentGrossPerSecond: Double = 0

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var liveActivity: Activity<SalaryTimerAttributes>?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    private let liveActivityRefreshInterval: Duration = .seconds(15)

    var isRunning: Bool { state == .running }

    /// The one meter for the whole app, including Siri and Shortcuts (they can run before any
    /// window exists).
    static let shared = SalaryTimerStore()

    init(defaults: UserDefaults = .standard, restoresSession: Bool = true) {
        self.defaults = defaults
        if restoresSession {
            restore()
            reconcileLiveActivities()
        }
    }

    // MARK: Derived values

    func elapsed(at now: Date = .now) -> TimeInterval {
        guard state == .running, let segmentStartDate else { return lockedDuration }
        return lockedDuration + max(0, now.timeIntervalSince(segmentStartDate))
    }

    func netEarned(at now: Date = .now) -> Double {
        guard state == .running, let segmentStartDate else { return lockedNet }
        return lockedNet + max(0, now.timeIntervalSince(segmentStartDate)) * segmentNetPerSecond
    }

    func grossEarned(at now: Date = .now) -> Double {
        guard state == .running, let segmentStartDate else { return lockedGross }
        return lockedGross + max(0, now.timeIntervalSince(segmentStartDate)) * segmentGrossPerSecond
    }

    // MARK: Transitions

    /// Idle → Running, or Paused → Running (resume). Captures the current Profile rate.
    func start(at now: Date = .now) {
        guard state != .running else { return }
        let rates = RateCalculator.fromDefaults(defaults)
        if state == .idle {
            sessionStartDate = now
        }
        segmentStartDate = now
        segmentNetPerSecond = rates.netPerSecond
        segmentGrossPerSecond = rates.grossPerSecond
        state = .running
        persist()
        startOrUpdateLiveActivity(at: now)
        startRefreshLoop()
    }

    /// Running → Paused. Locks in the current segment.
    func pause(at now: Date = .now) {
        guard state == .running else { return }
        lockCurrentSegment(at: now)
        state = .paused
        persist()
        stopRefreshLoop()
        updateLiveActivity(at: now)
    }

    /// Folds the running segment into the locked totals (same math as a Pause).
    private func lockCurrentSegment(at now: Date) {
        lockedDuration = elapsed(at: now)
        lockedNet = netEarned(at: now)
        lockedGross = grossEarned(at: now)
        segmentStartDate = nil
    }

    /// What Undo needs to put a just-archived session back (as Paused).
    struct ArchivedSession {
        let record: SalarySession
        let sessionStartDate: Date?
        let lockedDuration: TimeInterval
        let lockedNet: Double
        let lockedGross: Double
    }

    /// Running or Paused → Idle. While running, the current segment is locked in exactly like a
    /// Pause first. Saves the session to Records and returns what Undo needs, or `nil` if nothing
    /// was metered (the meter still resets).
    @discardableResult
    func stopAndArchive(in context: ModelContext, at now: Date = .now) -> ArchivedSession? {
        guard state != .idle else { return nil }
        if state == .running {
            lockCurrentSegment(at: now)
        }
        let snapshot = (sessionStartDate, lockedDuration, lockedNet, lockedGross)
        guard let session = makeSession(endDate: now) else {
            clearSession()
            return nil
        }
        context.insert(session)
        clearSession()
        return ArchivedSession(
            record: session,
            sessionStartDate: snapshot.0,
            lockedDuration: snapshot.1,
            lockedNet: snapshot.2,
            lockedGross: snapshot.3
        )
    }

    /// Undo of Stop & Archive / Archive & Reset: removes the record and restores the session as
    /// Paused with its locked totals (nothing is recomputed from the current rate).
    func undoArchive(_ archived: ArchivedSession, in context: ModelContext) {
        guard state == .idle else { return }
        context.delete(archived.record)
        sessionStartDate = archived.sessionStartDate
        segmentStartDate = nil
        lockedDuration = archived.lockedDuration
        lockedNet = archived.lockedNet
        lockedGross = archived.lockedGross
        segmentNetPerSecond = 0
        segmentGrossPerSecond = 0
        state = .paused
        persist()
        startOrUpdateLiveActivity(at: .now)
    }

    #if HIDDEN_TOOLS_1
    /// Hidden full reset: saves any metered time, then returns to Idle and ends all Live Activities.
    /// Only Hidden Tools' Reset App calls it, so it's compiled only into beta builds.
    func resetAll(in context: ModelContext, at now: Date = .now) {
        if state == .running { pause(at: now) }
        if let session = makeSession(endDate: now) {
            context.insert(session)
        }
        clearSession()
        endAllLiveActivities()
    }
    #endif

    private func makeSession(endDate: Date) -> SalarySession? {
        guard lockedDuration > 0 else { return nil }
        return SalarySession(
            endDate: endDate,
            totalEarned: lockedNet,
            duration: lockedDuration,
            unitPrice: lockedNet / lockedDuration,
            startDate: sessionStartDate,
            grossEarned: lockedGross
        )
    }

    private func clearSession() {
        state = .idle
        sessionStartDate = nil
        segmentStartDate = nil
        lockedDuration = 0
        lockedNet = 0
        lockedGross = 0
        segmentNetPerSecond = 0
        segmentGrossPerSecond = 0
        persist()
        stopRefreshLoop()
        endLiveActivity()
    }

    // MARK: Persistence

    private enum Keys {
        static let state = "meter.state"
        static let sessionStart = "meter.sessionStart"
        static let segmentStart = "meter.segmentStart"
        static let lockedDuration = "meter.lockedDuration"
        static let lockedNet = "meter.lockedNet"
        static let lockedGross = "meter.lockedGross"
        static let segmentNet = "meter.segmentNetPerSecond"
        static let segmentGross = "meter.segmentGrossPerSecond"
    }

    private func persist() {
        defaults.set(state.rawValue, forKey: Keys.state)
        defaults.set(sessionStartDate, forKey: Keys.sessionStart)
        defaults.set(segmentStartDate, forKey: Keys.segmentStart)
        defaults.set(lockedDuration, forKey: Keys.lockedDuration)
        defaults.set(lockedNet, forKey: Keys.lockedNet)
        defaults.set(lockedGross, forKey: Keys.lockedGross)
        defaults.set(segmentNetPerSecond, forKey: Keys.segmentNet)
        defaults.set(segmentGrossPerSecond, forKey: Keys.segmentGross)
    }

    private func restore() {
        let restored = MeterState(rawValue: defaults.string(forKey: Keys.state) ?? "") ?? .idle
        sessionStartDate = defaults.object(forKey: Keys.sessionStart) as? Date
        segmentStartDate = defaults.object(forKey: Keys.segmentStart) as? Date
        lockedDuration = defaults.double(forKey: Keys.lockedDuration)
        lockedNet = defaults.double(forKey: Keys.lockedNet)
        lockedGross = defaults.double(forKey: Keys.lockedGross)
        segmentNetPerSecond = defaults.double(forKey: Keys.segmentNet)
        segmentGrossPerSecond = defaults.double(forKey: Keys.segmentGross)

        // A running session without a segment start is corrupt; keep what was locked in as paused.
        if restored == .running && segmentStartDate == nil {
            state = lockedDuration > 0 ? .paused : .idle
        } else {
            state = restored
        }
    }

    // MARK: Live Activity

    /// Awaits the Live Activity for the current state (update, or end when idle). Background
    /// intents call this so the work finishes before iOS suspends the app.
    func syncLiveActivity() async {
        if state == .idle {
            liveActivity = nil
            for activity in Activity<SalaryTimerAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        } else if let liveActivity {
            await liveActivity.update(ActivityContent(state: liveActivityState(at: .now), staleDate: nil))
        }
    }

    private func liveActivityState(at now: Date) -> SalaryTimerAttributes.ContentState {
        let elapsedNow = elapsed(at: now)
        return SalaryTimerAttributes.ContentState(
            sessionStartDate: now.addingTimeInterval(-elapsedNow),
            amountAnchorDate: now,
            startingAmount: netEarned(at: now),
            earningPerSecond: segmentNetPerSecond,
            pausedAt: state == .paused ? now : nil,
            currencySymbol: defaults.string(forKey: ProfileKeys.currencySymbol) ?? Money.defaultSymbol,
            goalAmount: SessionGoal.current(defaults)
        )
    }

    /// On launch: reattach to the activity of a restored session, or end leftovers.
    private func reconcileLiveActivities() {
        let activities = Activity<SalaryTimerAttributes>.activities
        guard state != .idle else {
            endAllLiveActivities()
            return
        }

        liveActivity = activities.first
        for extra in activities.dropFirst() {
            Task { await extra.end(nil, dismissalPolicy: .immediate) }
        }

        if liveActivity != nil {
            updateLiveActivity(at: .now)
        } else if state == .running {
            startOrUpdateLiveActivity(at: .now)
        }
        if state == .running {
            startRefreshLoop()
        }
    }

    private func startOrUpdateLiveActivity(at now: Date) {
        if liveActivity != nil {
            updateLiveActivity(at: now)
            return
        }
        // A $0 rate still gets an activity (user chose Start Anyway); the widget shows "No rate set".
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let content = ActivityContent(state: liveActivityState(at: now), staleDate: nil)
        do {
            liveActivity = try Activity.request(
                attributes: SalaryTimerAttributes(),
                content: content,
                pushType: nil
            )
        } catch {
            liveActivity = nil
        }
    }

    private func updateLiveActivity(at now: Date) {
        guard let liveActivity else { return }
        let content = ActivityContent(state: liveActivityState(at: now), staleDate: nil)
        Task { await liveActivity.update(content) }
    }

    private func endLiveActivity() {
        guard let activity = liveActivity else { return }
        liveActivity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    private func endAllLiveActivities() {
        liveActivity = nil
        for activity in Activity<SalaryTimerAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    /// The widget computes the amount at render time, so nudge it periodically while running.
    private func startRefreshLoop() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self, liveActivityRefreshInterval] in
            while !Task.isCancelled {
                try? await Task.sleep(for: liveActivityRefreshInterval)
                guard !Task.isCancelled else { return }
                self?.updateLiveActivity(at: .now)
            }
        }
    }

    private func stopRefreshLoop() {
        refreshTask?.cancel()
        refreshTask = nil
    }
}
