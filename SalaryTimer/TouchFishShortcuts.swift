//
//  TouchFishShortcuts.swift
//  SalaryTimer
//
//  Created by Eric Feng on 12/2/26.
//

import AppIntents

/// Siri phrases and the actions shown in Shortcuts, Spotlight and the Action Button.
/// Phrases are a public contract once shipped: add new ones, never rename or remove.
struct TouchFishShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartMeterIntent(),
            phrases: [
                "Start \(.applicationName)",
                "Start the meter in \(.applicationName)",
                "Clock in with \(.applicationName)"
            ],
            shortTitle: "Start Meter",
            systemImageName: "play.fill"
        )
        AppShortcut(
            intent: PauseMeterIntent(),
            phrases: [
                "Pause \(.applicationName)",
                "Take a break in \(.applicationName)"
            ],
            shortTitle: "Pause Meter",
            systemImageName: "pause.fill"
        )
        AppShortcut(
            intent: ResumeMeterIntent(),
            phrases: [
                "Resume \(.applicationName)",
                "Continue \(.applicationName)"
            ],
            shortTitle: "Resume Meter",
            systemImageName: "play.fill"
        )
        AppShortcut(
            intent: StopMeterIntent(),
            phrases: [
                "Stop \(.applicationName)",
                "Stop and archive in \(.applicationName)",
                "Clock out with \(.applicationName)"
            ],
            shortTitle: "Stop & Archive",
            systemImageName: "stop.fill"
        )
        AppShortcut(
            intent: ToggleMeterIntent(),
            phrases: [
                "Start or pause \(.applicationName)",
                "Toggle \(.applicationName)"
            ],
            shortTitle: "Start or Pause",
            systemImageName: "playpause.fill"
        )
        AppShortcut(
            intent: EarnedTodayIntent(),
            phrases: [
                "How much have I earned in \(.applicationName)",
                "How much did I make today in \(.applicationName)"
            ],
            shortTitle: "Earned Today",
            systemImageName: "dollarsign.circle"
        )
    }
}
