//
//  OnboardingView.swift
//  SalaryTimer
//
//  Created by Eric Feng on 11/23/26.
//

import SwiftUI

/// First-launch setup, one quick step at a time: Welcome → How are you paid? (Hourly, Weekly,
/// Bi-weekly, Monthly or Annual) → Amount →
/// Want it more precise? → How it works. Values save as they're entered, to the same `profile.*`
/// keys Settings uses. "Set Up Later in Settings" jumps straight to How it works.
struct OnboardingView: View {
    enum Page: Int, CaseIterable {
        case welcome, pay, amount, extras, howItWorks
    }

    @AppStorage(ProfileKeys.incomeType) private var incomeType: Int = 0
    @AppStorage(ProfileKeys.hourlyRate) private var hourlyRateText: String = ""
    @AppStorage(ProfileKeys.monthlyIncome) private var monthlyIncomeText: String = ""
    @AppStorage(ProfileKeys.hoursPerDay) private var hoursPerDayText: String = ""
    @AppStorage(ProfileKeys.daysPerMonth) private var daysPerMonthText: String = ""
    @AppStorage(ProfileKeys.biweeklyIncome) private var biweeklyIncomeText: String = ""
    @AppStorage(ProfileKeys.daysPerBiweekly) private var daysPerBiweeklyText: String = ""
    @AppStorage(ProfileKeys.weeklyIncome) private var weeklyIncomeText: String = ""
    @AppStorage(ProfileKeys.daysPerWeek) private var daysPerWeekText: String = ""
    @AppStorage(ProfileKeys.annualIncome) private var annualIncomeText: String = ""
    @AppStorage(ProfileKeys.daysPerYear) private var daysPerYearText: String = ""
    @AppStorage(ProfileKeys.taxRate) private var taxRateText: String = ""
    @AppStorage(ProfileKeys.sessionGoal) private var sessionGoalText: String = ""
    @AppStorage(ProfileKeys.currencySymbol) private var currencySymbol: String = Money.defaultSymbol

    @Environment(\.dismiss) private var dismiss

    @State private var page: Page = .welcome
    /// Pages actually visited, so Back skips the ones jumped over.
    @State private var history: [Page] = []
    @FocusState private var amountFocused: Bool

    /// Period-pay defaults, shown prefilled and only written if those settings are empty.
    /// Days per period come from `PayType.defaultDaysPerPeriod`.
    private let defaultHoursPerDay = "8"

    private var rates: RateCalculator {
        RateCalculator(
            incomeType: incomeType,
            hourlyRateText: hourlyRateText,
            monthlyIncomeText: monthlyIncomeText,
            hoursPerDayText: hoursPerDayText,
            daysPerMonthText: daysPerMonthText,
            biweeklyIncomeText: biweeklyIncomeText,
            daysPerBiweeklyText: daysPerBiweeklyText,
            weeklyIncomeText: weeklyIncomeText,
            daysPerWeekText: daysPerWeekText,
            annualIncomeText: annualIncomeText,
            daysPerYearText: daysPerYearText,
            deductionText: taxRateText
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView {
                pageContent
                    .id(page)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing),
                        removal: .move(edge: .leading)
                    ).combined(with: .opacity))
                    .padding(.horizontal, 28)
                    .padding(.top, 24)
                    .padding(.bottom, 12)
                    .frame(maxWidth: 520)
                    .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        // Buttons stay pinned (and ride above the keyboard).
        .safeAreaInset(edge: .bottom) {
            bottomButtons
                .frame(maxWidth: 440)
                .padding(.horizontal, 28)
                .padding(.top, 12)
                .padding(.bottom, 8)
        }
        .presentationDetents([.large])
        .interactiveDismissDisabled()
    }

    // MARK: - Chrome

    private var topBar: some View {
        HStack {
            Button {
                goBack()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 30, height: 30)
            }
            // Liquid Glass circle, like the Records month arrows.
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.regular)
            .opacity(page == .welcome ? 0 : 1)
            .disabled(page == .welcome)
            .accessibilityLabel("Back")

            Spacer()

            HStack(spacing: 8) {
                ForEach(Page.allCases, id: \.self) { dot in
                    Circle()
                        .fill(dot == page ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                        .frame(width: 6, height: 6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(page.rawValue + 1) of \(Page.allCases.count)")

            Spacer()

            // Balances the back button so the dots stay centred.
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var bottomButtons: some View {
        VStack(spacing: 4) {
            switch page {
            case .welcome:
                primaryButton("Get Started") { go(to: .pay) }
                setUpLaterButton
            case .pay:
                // Tapping a card advances; nothing to continue with yet.
                setUpLaterButton
            case .amount:
                primaryButton("Continue", enabled: rates.isIncomeSet) {
                    fillPeriodDefaultsIfEmpty()
                    go(to: .extras)
                }
                setUpLaterButton
            case .extras:
                primaryButton("Continue") { go(to: .howItWorks) }
                setUpLaterButton
            case .howItWorks:
                primaryButton(rates.isIncomeSet ? "Start Metering" : "Done") { dismiss() }
            }
        }
    }

    private func primaryButton(_ title: String, enabled: Bool = true, action: @escaping @MainActor () -> Void) -> some View {
        Button {
            action()
        } label: {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 30)
        }
        .buttonStyle(.glassProminent)
        .tint(.blue)
        .controlSize(.large)
        .disabled(!enabled)
    }

    /// Like iOS setup screens: a quiet text button under Continue.
    private var setUpLaterButton: some View {
        Button("Set Up Later in Settings") { go(to: .howItWorks) }
            .font(.body.weight(.medium))
            .tint(.blue)
            .buttonStyle(.borderless)
            .padding(.vertical, 10)
    }

    // MARK: - Pages

    @ViewBuilder
    private var pageContent: some View {
        switch page {
        case .welcome: welcomePage
        case .pay: payPage
        case .amount: amountPage
        case .extras: extrasPage
        case .howItWorks: howItWorksPage
        }
    }

    private var welcomePage: some View {
        VStack(spacing: 14) {
            Image(systemName: "fish.fill")
                .font(.system(size: 56))
                .foregroundStyle(.blue.gradient)
                .padding(.top, 40)
                .accessibilityHidden(true)
            Text("Touch Fish")
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
            Text("See what you earn, second by second.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var payPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            pageTitle("How are you paid?")
            // Five cards, tighter than other pages so they fit a small iPhone without scrolling.
            VStack(spacing: 12) {
                payCard(type: .hourly, symbol: "clock.fill", color: .blue, subtitle: "Paid by the hour")
                payCard(type: .weekly, symbol: "calendar.day.timeline.left", color: .teal, subtitle: "Paid every week")
                payCard(type: .biweekly, symbol: "calendar.badge.clock", color: .purple, subtitle: "Paid every two weeks")
                payCard(type: .monthly, symbol: "calendar", color: .green, subtitle: "A monthly salary")
                payCard(type: .annual, symbol: "banknote.fill", color: .indigo, subtitle: "A yearly salary")
            }
        }
    }

    private func payCard(type: PayType, symbol: String, color: Color, subtitle: String) -> some View {
        Button {
            incomeType = type.rawValue
            go(to: .amount)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(color)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(type.title).font(.headline)
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if incomeType == type.rawValue && hasAnyIncome {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(color)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentCard(cornerRadius: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var amountPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            pageTitle(amountTitle)

            VStack(alignment: .leading, spacing: 6) {
                // .center, not .firstTextBaseline: a Menu reports its bottom edge as its baseline,
                // which dropped the symbol. Same font on both sides keeps the baselines level.
                HStack(alignment: .center, spacing: 8) {
                    Menu {
                        Picker("Currency", selection: $currencySymbol) {
                            ForEach(Money.symbols, id: \.self) { Text($0).tag($0) }
                        }
                    } label: {
                        HStack(spacing: 2) {
                            Text(currencySymbol)
                            Image(systemName: "chevron.down")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    }
                    .tint(.primary)
                    .accessibilityLabel("Currency, \(currencySymbol)")

                    TextField(amountPlaceholder, text: amountBinding)
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .keyboardType(.decimalPad)
                        .monospacedDigit()
                        .focused($amountFocused)
                }
                Text(amountCaption)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if payType != .hourly {
                VStack(spacing: 0) {
                    numberRow("Hours a day", text: $hoursPerDayText, placeholder: defaultHoursPerDay)
                    Divider()
                    switch payType {
                    case .weekly:
                        numberRow("Days a week", text: $daysPerWeekText, placeholder: PayType.weekly.defaultDaysPerPeriod ?? "")
                    case .biweekly:
                        numberRow("Days in two weeks", text: $daysPerBiweeklyText, placeholder: PayType.biweekly.defaultDaysPerPeriod ?? "")
                    case .monthly:
                        numberRow("Days a month", text: $daysPerMonthText, placeholder: PayType.monthly.defaultDaysPerPeriod ?? "")
                    case .annual:
                        numberRow("Days a year", text: $daysPerYearText, placeholder: PayType.annual.defaultDaysPerPeriod ?? "")
                    case .hourly:
                        EmptyView()
                    }
                }
                .padding(.horizontal, 16)
                .contentCard(cornerRadius: 16)
            }

            Text(ValueLabels.perSecond(previewRates.netPerSecond, symbol: currencySymbol))
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
        }
        .onAppear {
            fillPeriodDefaultsIfEmpty()
            amountFocused = true
        }
    }

    private var extrasPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                pageTitle("Want it more precise?")
                Text("Both optional. You can change them in Settings.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            optionalField("Deductions", footnote: "Tax and withholdings, as one %.", unit: "%", text: $taxRateText)
            optionalField("Session goal", footnote: "A target for each session, just for fun.", unit: currencySymbol, text: $sessionGoalText)
        }
    }

    /// The main flow, shown with the Meter's real state chips and button colours.
    private var howItWorksPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            pageTitle("How it works")

            VStack(spacing: 0) {
                flowRow(state: .idle, caption: "Clock in.", pills: [
                    .init(title: "Start", symbol: "play.fill", tint: .blue)
                ])
                Divider().padding(.vertical, 14)
                flowRow(state: .running, caption: "Take a break, or stop.", pills: [
                    .init(title: "Pause", symbol: "pause.fill", tint: .orange),
                    .init(title: "Stop & Archive", symbol: "stop.fill", tint: nil)
                ])
                Divider().padding(.vertical, 14)
                flowRow(state: .paused, caption: "Archive & Reset saves it to Records.", pills: [
                    .init(title: "Resume", symbol: "play.fill", tint: .green),
                    .init(title: "Archive & Reset", symbol: "archivebox.fill", tint: nil)
                ])
            }
            .padding(18)
            .contentCard(cornerRadius: 20)

            Text("Everything stays on your device.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
    }

    private struct Pill: Hashable {
        let title: String
        let symbol: String
        /// `nil` = plain glass (secondary actions), like on the Meter.
        let tint: Color?
    }

    private func flowRow(state: MeterState, caption: String, pills: [Pill]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                StateChip(state: state)
                ForEach(pills, id: \.self) { pill in
                    Label(pill.title, systemImage: pill.symbol)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .foregroundStyle(pill.tint == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .glassEffect(pill.tint.map { .regular.tint($0) } ?? .regular, in: .capsule)
                }
            }
            .minimumScaleFactor(0.8)
            .accessibilityHidden(true)
            Text(caption)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(pills.map(\.title).formatted(.list(type: .or))). \(caption)")
    }

    // MARK: - Pieces

    private func pageTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(.title2, design: .rounded).weight(.bold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    private func numberRow(_ title: String, text: Binding<String>, placeholder: String) -> some View {
        LabeledContent(title) {
            TextField(placeholder, text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
        }
        .padding(.vertical, 12)
    }

    private func optionalField(_ title: String, footnote: String, unit: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent(title) {
                HStack(spacing: 6) {
                    TextField("Optional", text: text)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                    Text(unit).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .contentCard(cornerRadius: 16)
            Text(footnote)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
        }
    }

    // MARK: - Logic

    private var hasAnyIncome: Bool {
        !hourlyRateText.isEmpty || !weeklyIncomeText.isEmpty || !biweeklyIncomeText.isEmpty
            || !monthlyIncomeText.isEmpty || !annualIncomeText.isEmpty
    }

    private var payType: PayType { PayType(stored: incomeType) }

    private var amountTitle: String {
        switch payType {
        case .hourly: "What's your hourly rate?"
        case .monthly: "What's your monthly income?"
        case .biweekly: "What's your pay every two weeks?"
        case .weekly: "What's your weekly pay?"
        case .annual: "What's your annual salary?"
        }
    }

    private var amountPlaceholder: String {
        switch payType {
        case .hourly: "28"
        case .monthly: "4000"
        case .biweekly: "3200"
        case .weekly: "1600"
        case .annual: "83200"
        }
    }

    private var amountBinding: Binding<String> {
        switch payType {
        case .hourly: $hourlyRateText
        case .monthly: $monthlyIncomeText
        case .biweekly: $biweeklyIncomeText
        case .weekly: $weeklyIncomeText
        case .annual: $annualIncomeText
        }
    }

    private var amountCaption: String {
        switch payType {
        case .hourly: "per hour"
        case .monthly: "per month"
        case .biweekly: "every two weeks"
        case .weekly: "per week"
        case .annual: "per year"
        }
    }

    /// The live per-second line counts the prefilled days defaults before they're saved.
    private var previewRates: RateCalculator {
        RateCalculator(
            incomeType: incomeType,
            hourlyRateText: hourlyRateText,
            monthlyIncomeText: monthlyIncomeText,
            hoursPerDayText: hoursPerDayText.isEmpty ? defaultHoursPerDay : hoursPerDayText,
            daysPerMonthText: daysPerMonthText.isEmpty ? (PayType.monthly.defaultDaysPerPeriod ?? "") : daysPerMonthText,
            biweeklyIncomeText: biweeklyIncomeText,
            daysPerBiweeklyText: daysPerBiweeklyText.isEmpty ? (PayType.biweekly.defaultDaysPerPeriod ?? "") : daysPerBiweeklyText,
            weeklyIncomeText: weeklyIncomeText,
            daysPerWeekText: daysPerWeekText.isEmpty ? (PayType.weekly.defaultDaysPerPeriod ?? "") : daysPerWeekText,
            annualIncomeText: annualIncomeText,
            daysPerYearText: daysPerYearText.isEmpty ? (PayType.annual.defaultDaysPerPeriod ?? "") : daysPerYearText,
            deductionText: taxRateText
        )
    }

    /// Period pay types: writes 8 h/day and the period's default days, only into empty settings.
    private func fillPeriodDefaultsIfEmpty() {
        guard let days = payType.defaultDaysPerPeriod else { return }
        if hoursPerDayText.isEmpty { hoursPerDayText = defaultHoursPerDay }
        switch payType {
        case .monthly:
            if daysPerMonthText.isEmpty { daysPerMonthText = days }
        case .biweekly:
            if daysPerBiweeklyText.isEmpty { daysPerBiweeklyText = days }
        case .weekly:
            if daysPerWeekText.isEmpty { daysPerWeekText = days }
        case .annual:
            if daysPerYearText.isEmpty { daysPerYearText = days }
        case .hourly:
            break
        }
    }

    private func go(to next: Page) {
        amountFocused = false
        history.append(page)
        withAnimation(.easeInOut(duration: 0.25)) { page = next }
    }

    private func goBack() {
        guard let previous = history.popLast() else { return }
        amountFocused = false
        withAnimation(.easeInOut(duration: 0.25)) { page = previous }
    }
}
