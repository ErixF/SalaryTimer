//
//  MeterControl.swift
//  SalaryTimer
//
//  Created by Eric Feng on 12/2/26.
//

import AppIntents
import Foundation

// MARK: - Meter state

enum MeterState: String {
    case idle
    case running
    case paused
}

// MARK: - Hook for intents

/// What the Lock Screen buttons need from the meter. The app implements it
/// (`AppMeterController`); the widget only compiles the intents that call it.
@MainActor
protocol MeterControlling: AnyObject {
    /// Pauses a running session. Returns the session total, or `nil` if it wasn't running.
    func pauseFromIntent() async -> Double?
    /// Resumes a paused session (never gated). Returns the session total, or `nil` if it wasn't paused.
    func resumeFromIntent() async -> Double?
    /// The currency symbol for spoken amounts.
    var currencySymbol: String { get }
}

/// Set by the app in `SalaryTimerApp.init()`, before any intent can run.
/// Always `nil` in the widget extension, where these intents are never performed.
@MainActor
enum MeterControl {
    static var controller: MeterControlling?
}

// MARK: - Lock Screen intents

/// Pauses the meter. Also the Live Activity's Pause button, so it's compiled into the widget;
/// it always runs in the app process.
struct PauseMeterIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Pause Meter"
    static let description = IntentDescription("Pauses the running Touch Fish session.")
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let controller = MeterControl.controller else {
            return .result(dialog: "Open Touch Fish to use the meter.")
        }
        guard let total = await controller.pauseFromIntent() else {
            return .result(dialog: "Touch Fish isn't running.")
        }
        return .result(dialog: "Paused at \(Money.string(total, symbol: controller.currencySymbol)).")
    }
}

/// Resumes a paused session, never gated (the session already has its rate). Also the Live
/// Activity's Resume button; always runs in the app process.
struct ResumeMeterIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Resume Meter"
    static let description = IntentDescription("Resumes a paused Touch Fish session.")
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let controller = MeterControl.controller else {
            return .result(dialog: "Open Touch Fish to use the meter.")
        }
        guard let total = await controller.resumeFromIntent() else {
            return .result(dialog: "There's no paused session. Say “Start Touch Fish” to start one.")
        }
        return .result(dialog: "Resumed. This session is at \(Money.string(total, symbol: controller.currencySymbol)).")
    }
}
