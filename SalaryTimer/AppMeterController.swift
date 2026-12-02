//
//  AppMeterController.swift
//  SalaryTimer
//
//  Created by Eric Feng on 12/2/26.
//

import Foundation
import SwiftData

/// The app-side entry point for Siri, Shortcuts and the Lock Screen buttons. Calls the same
/// store functions as the Meter's buttons, then saves Records and awaits the Live Activity,
/// because a background run can be suspended as soon as the intent returns.
@MainActor
final class AppMeterController: MeterControlling {
    static let shared = AppMeterController(
        store: .shared,
        container: AppModel.container,
        router: .shared,
        defaults: .standard
    )

    private let store: SalaryTimerStore
    private let container: ModelContainer
    private let router: SettingsRouter
    private let defaults: UserDefaults

    init(store: SalaryTimerStore, container: ModelContainer, router: SettingsRouter, defaults: UserDefaults) {
        self.store = store
        self.container = container
        self.router = router
        self.defaults = defaults
    }

    var state: MeterState { store.state }

    var currencySymbol: String {
        defaults.string(forKey: ProfileKeys.currencySymbol) ?? Money.defaultSymbol
    }

    /// The open session's net total so far.
    var sessionTotal: Double { store.netEarned(at: .now) }

    /// The rate the next Start uses, e.g. `$40.00/hr`.
    var hourlyRateText: String {
        ValueLabels.hourlyRate(RateCalculator.fromDefaults(defaults).netHourly, symbol: currencySymbol)
    }

    var firstMissingIncomeField: RateCalculator.MissingIncomeField? {
        RateCalculator.fromDefaults(defaults).missingFields.first
    }

    // MARK: Actions

    func start() async {
        store.start()
        await store.syncLiveActivity()
    }

    func pauseFromIntent() async -> Double? {
        guard store.state == .running else { return nil }
        store.pause()
        await store.syncLiveActivity()
        return store.netEarned(at: .now)
    }

    func resumeFromIntent() async -> Double? {
        guard store.state == .paused else { return nil }
        store.start()
        await store.syncLiveActivity()
        return store.netEarned(at: .now)
    }

    /// Saves the session to Records (saved right away, not on the next autosave) and resets the
    /// meter. Returns the saved amount, or `nil` if nothing was metered.
    func stopAndArchive() async -> Double? {
        let context = container.mainContext
        guard let archived = store.stopAndArchive(in: context) else {
            await store.syncLiveActivity()
            return nil
        }
        try? context.save()
        defaults.set(true, forKey: ProfileKeys.hasArchived)
        await store.syncLiveActivity()
        return archived.record.totalEarned
    }

    /// Opens Settings → Income on `field` once the app is in the foreground.
    func openIncomeSettings(focusing field: RateCalculator.MissingIncomeField) {
        router.open(.income(focusing: field.settingsField))
    }

    /// Today's saved records (by end date, like the Meter's "Today so far") plus the open session.
    func todaySummary(now: Date = .now) -> TodaySummary {
        let startOfDay = Calendar.current.startOfDay(for: now)
        let descriptor = FetchDescriptor<SalarySession>(predicate: #Predicate { $0.endDate >= startOfDay })
        let records = (try? container.mainContext.fetch(descriptor)) ?? []
        return TodaySummary.make(
            recordTotals: records.map(\.totalEarned),
            sessionTotal: store.state == .idle ? nil : sessionTotal
        )
    }
}

/// "Earned today": today's saved records plus the open session, if any.
struct TodaySummary: Equatable {
    let recordsTotal: Double
    /// `nil` when the meter is idle.
    let sessionTotal: Double?

    var total: Double { recordsTotal + (sessionTotal ?? 0) }

    static func make(recordTotals: [Double], sessionTotal: Double?) -> TodaySummary {
        TodaySummary(recordsTotal: recordTotals.reduce(0, +), sessionTotal: sessionTotal)
    }
}
