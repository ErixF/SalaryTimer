//
//  MeterIntents.swift
//  SalaryTimer
//
//  Created by Eric Feng on 12/2/26.
//

import AppIntents
import Foundation

// Siri / Shortcuts actions that only the app needs. Pause and Resume live in
// Shared/MeterControl.swift because the Lock Screen buttons use them too.
// Type names and phrases are a public contract once shipped: add, never rename or remove.

/// Spoken failures. Siri reads the message instead of a generic error.
enum MeterIntentError: Error, CustomLocalizedStringResourceConvertible {
    case incomeMissing

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .incomeMissing: "Set your income in Touch Fish first."
        }
    }
}

private extension AppMeterController {
    func money(_ value: Double) -> String {
        Money.string(value, symbol: currencySymbol)
    }
}

/// Start (Idle), resume (Paused) or nothing (Running). With income missing it asks to continue in
/// the app and opens Settings → Income on the first missing field; voice-only contexts just say so.
@MainActor
private func startOrResume(_ intent: some AppIntent, controller: AppMeterController) async throws -> IntentDialog {
    switch controller.state {
    case .running:
        return "Touch Fish is already running."
    case .paused:
        let total = await controller.resumeFromIntent() ?? controller.sessionTotal
        return "Resumed. This session is at \(controller.money(total))."
    case .idle:
        if let field = controller.firstMissingIncomeField {
            guard intent.systemContext.currentMode.canContinueInForeground else {
                throw MeterIntentError.incomeMissing
            }
            try await intent.continueInForeground("Set your income in Touch Fish first.", alwaysConfirm: true)
            controller.openIncomeSettings(focusing: field)
            return "Opening Settings so you can add your income."
        }
        await controller.start()
        return "Touch Fish is running at \(controller.hourlyRateText)."
    }
}

// MARK: - Start

struct StartMeterIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start Meter"
    static let description = IntentDescription("Starts the Touch Fish meter, or resumes a paused session.")
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: try await startOrResume(self, controller: .shared))
    }
}

// MARK: - Stop & Archive

struct StopMeterIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop & Archive"
    static let description = IntentDescription("Stops the meter and saves the session to Records.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let controller = AppMeterController.shared
        guard controller.state != .idle else {
            return .result(dialog: "Touch Fish isn't running, so there's nothing to save.")
        }
        // No Undo toast when the screen is off, so voice always confirms first.
        try await requestConfirmation(dialog: "Stop and save \(controller.money(controller.sessionTotal)) to Records?")
        // perform() can be re-run from the top; check again before the irreversible step.
        guard controller.state != .idle else {
            return .result(dialog: "That session is already saved.")
        }
        guard let saved = await controller.stopAndArchive() else {
            return .result(dialog: "Nothing was metered, so nothing was saved. The meter is reset.")
        }
        return .result(dialog: "Saved \(controller.money(saved)) to Records.")
    }
}

// MARK: - Start or Pause

/// One action for the Action Button and automations.
struct ToggleMeterIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start or Pause Meter"
    static let description = IntentDescription("Pauses Touch Fish if it's running; otherwise starts or resumes it.")
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let controller = AppMeterController.shared
        if controller.state == .running, let total = await controller.pauseFromIntent() {
            return .result(dialog: "Paused at \(controller.money(total)).")
        }
        return .result(dialog: try await startOrResume(self, controller: controller))
    }
}

// MARK: - Earned today

struct EarnedTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Earned Today"
    static let description = IntentDescription("Tells you how much you've earned today, including the session in progress.")
    static var supportedModes: IntentModes { .background }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let controller = AppMeterController.shared
        let summary = controller.todaySummary()
        if let session = summary.sessionTotal {
            return .result(
                value: summary.total,
                dialog: "This session is at \(controller.money(session)), and \(controller.money(summary.total)) today in total."
            )
        }
        if summary.total == 0 {
            return .result(value: 0, dialog: "Nothing saved today yet.")
        }
        return .result(value: summary.total, dialog: "You've made \(controller.money(summary.total)) today.")
    }
}
