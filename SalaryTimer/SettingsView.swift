//
//  SettingsView.swift
//  SalaryTimer
//
//  Created by Eric Feng on 6/5/26.
//

import AppIntents
import SwiftUI
import UIKit

/// Settings, laid out like the system Settings app: a root list of icon rows that open detail
/// pages. On wide screens (Duo inner display, iPad) the list and the selected page sit side by
/// side; on phones the list pushes each page.
struct SettingsView: View {
    /// True when shown as a sheet (Alternative Look on wide screens): adds an X to close.
    var isSheet = false
    /// Changed by `RootTabView` when the user leaves the Settings tab: return to the root list.
    var resetID: UUID? = nil

    enum Pane: Hashable {
        case currency, income, deductions, sessionGoal
    }

    @AppStorage(ProfileKeys.incomeType) private var incomeType: Int = 0
    @AppStorage(ProfileKeys.hourlyRate) private var hourlyRateText: String = ""
    @AppStorage(ProfileKeys.monthlyIncome) private var monthlyIncomeText: String = ""
    @AppStorage(ProfileKeys.taxRate) private var taxRateText: String = ""
    @AppStorage(ProfileKeys.hoursPerDay) private var hoursPerDayText: String = ""
    @AppStorage(ProfileKeys.daysPerMonth) private var daysPerMonthText: String = ""
    @AppStorage(ProfileKeys.biweeklyIncome) private var biweeklyIncomeText: String = ""
    @AppStorage(ProfileKeys.daysPerBiweekly) private var daysPerBiweeklyText: String = ""
    @AppStorage(ProfileKeys.weeklyIncome) private var weeklyIncomeText: String = ""
    @AppStorage(ProfileKeys.daysPerWeek) private var daysPerWeekText: String = ""
    @AppStorage(ProfileKeys.annualIncome) private var annualIncomeText: String = ""
    @AppStorage(ProfileKeys.daysPerYear) private var daysPerYearText: String = ""
    @AppStorage(ProfileKeys.currencySymbol) private var currencySymbol: String = Money.defaultSymbol
    @AppStorage(ProfileKeys.sessionGoal) private var sessionGoalText: String = ""
    @AppStorage(ProfileKeys.alternativeLook) private var alternativeLook = false
    @AppStorage(ProfileKeys.superMinimalLandscape) private var superMinimalLandscape = false

    @Environment(SalaryTimerStore.self) private var timerStore
    @Environment(SettingsRouter.self) private var router
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dismiss) private var dismiss

    @State private var selection: Pane?
    /// Always both columns on wide screens, like the Settings app (no overlay, no hiding).
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    /// Income Type's and Currency's inline wheels, expanded by tapping their rows (like Calendar's
    /// date rows).
    @State private var showsPayTypeWheel = false
    @State private var showsCurrencyWheel = false
    @State private var isOnScreen = false
    @FocusState private var focusedField: Field?

    /// Input fields, used to scroll the focused one clear of the keyboard and its Done button.
    enum Field: Hashable {
        case hourlyRate, monthlyIncome, biweeklyIncome, weeklyIncome, annualIncome
        case hoursPerDay, daysPerMonth, daysPerBiweekly, daysPerWeek, daysPerYear
        case deductions, sessionGoal
    }

    /// Room under the last footer so it scrolls clear of the floating tab bar.
    private let bottomScrollMargin: CGFloat = 72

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

    private var isLocked: Bool { timerStore.isRunning }

    /// Both columns visible (regular width), matching when NavigationSplitView shows list and page
    /// side by side. Computed in body, never stored.
    private var isSplit: Bool { horizontalSizeClass == .regular }

    /// Custom row fill on phones; on wide screens the sidebar keeps the system style so the
    /// selected row shows its highlight.
    private var rootRowBackground: RowBackground? {
        isSplit ? nil : RowBackground()
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            rootList
        } detail: {
            if let selection {
                pane(selection)
            } else {
                ScreenBackground().ignoresSafeArea()
            }
        }
        .navigationSplitViewStyle(.balanced)
        // Like the Settings app: the list never hides or overlays the page.
        .onChange(of: columnVisibility) { _, newValue in
            if newValue != .all { columnVisibility = .all }
        }
        .onAppear {
            // Wide screens show a page next to the list, like Settings; start on the first one.
            if horizontalSizeClass == .regular, selection == nil {
                selection = .currency
            }
            isOnScreen = true
            consumePendingDestination()
        }
        .onDisappear { isOnScreen = false }
        // Back to the root (what the old `.id` rebuild did): first page on wide screens, list on phones.
        .onChange(of: resetID) {
            selection = horizontalSizeClass == .regular ? .currency : nil
            showsPayTypeWheel = false
            showsCurrencyWheel = false
            focusedField = nil
        }
        // Only the visible Settings consumes a request (a kept-alive tab copy must not take it).
        .onChange(of: router.requestID) {
            if isOnScreen { consumePendingDestination() }
        }
    }

    /// Jumps to the requested row (from the Meter's Start gate or setup notice), then focuses its
    /// field once the page is on screen.
    private func consumePendingDestination() {
        guard let destination = router.pending else { return }
        router.pending = nil
        Task {
            // Let the tab or sheet finish appearing before pushing the page.
            try? await Task.sleep(for: .milliseconds(50))
            selection = destination.pane
            guard let field = destination.field else { return }
            try? await Task.sleep(for: .milliseconds(550))
            focusedField = field
        }
    }

    // MARK: - Root list

    private var rootList: some View {
        List(selection: $selection) {
            statusSection
            finishSetupSection

            Section {
                paneRow(.currency, title: "Currency", symbol: "dollarsign", color: .green, value: currencySymbol)
                paneRow(.income, title: "Income", symbol: "briefcase.fill", color: .blue, value: incomeSummary)
            } header: {
                Text("Income")
            }
            .listRowBackground(rootRowBackground)

            Section {
                paneRow(.deductions, title: "Deductions", symbol: "percent", color: .orange, value: deductionsSummary)
                paneRow(.sessionGoal, title: "Session Goal", symbol: "flag.checkered", color: .red, value: goalSummary)
            } header: {
                Text("Optional Settings")
            }
            .listRowBackground(rootRowBackground)

            // Opens Touch Fish's page in the Shortcuts app. Never locked.
            Section {
                ShortcutsLink()
                    .shortcutsLinkStyle(.automaticOutline)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            } header: {
                Text("Siri & Shortcuts")
            } footer: {
                Text("Try “Start Touch Fish”, “Pause Touch Fish” or “How much have I earned in Touch Fish?”. You can also put Touch Fish on the Action Button or in an automation.")
            }

            // Display toggles; not locked while running (they don't affect the rate).
            Section {
                Toggle(isOn: $alternativeLook) {
                    Label {
                        Text("iPhone Duo Special Look")
                    } icon: {
                        SettingsIcon(symbol: "rectangle.split.2x1", color: .gray)
                    }
                }
                Toggle(isOn: $superMinimalLandscape) {
                    Label {
                        Text("Super Minimal Landscape")
                    } icon: {
                        SettingsIcon(symbol: "iphone.landscape", color: .indigo)
                    }
                }
            } header: {
                Text("Alternative Look")
            } footer: {
                Text("iPhone Duo Special Look applies to iPhone Duo only. Super Minimal Landscape shows only the amount and time in landscape.")
            }
            .listRowBackground(rootRowBackground)

            // App Review 5.1.1(i) / 1.5: privacy policy and developer contact reachable in the app.
            // Links open in the browser (no in-app networking). They carry no selection tag, so in
            // the split layout tapping them never changes the selected page. Never locked.
            Section {
                linkRow("Privacy Policy", symbol: "hand.raised.fill", color: .blue,
                        url: URL(string: "https://github.com/ErixF/SalaryTimer/blob/main/docs/privacy.md"))
                linkRow("Support", symbol: "questionmark.circle.fill", color: .gray,
                        url: URL(string: "https://github.com/ErixF/SalaryTimer/blob/main/docs/support.md"))
            } header: {
                Text("About")
            }
            .listRowBackground(rootRowBackground)
        }
        .scrollContentBackground(.hidden)
        .background { ScreenBackground().ignoresSafeArea() }
        .navigationTitle("Settings")
        .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 340)
        .toolbar(removing: .sidebarToggle)
        .toolbar {
            if isSheet {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }

    private func paneRow(_ pane: Pane, title: String, symbol: String, color: Color, value: String) -> some View {
        NavigationLink(value: pane) {
            LabeledContent {
                Text(value)
                    .monospacedDigit()
            } label: {
                Label {
                    Text(title)
                } icon: {
                    SettingsIcon(symbol: symbol, color: color)
                }
            }
        }
    }

    /// A row that opens a web page in the browser, styled like the other root rows, with an
    /// outward arrow (as in the Settings app) instead of a chevron.
    @ViewBuilder
    private func linkRow(_ title: String, symbol: String, color: Color, url: URL?) -> some View {
        if let url {
            Link(destination: url) {
                LabeledContent {
                    Image(systemName: "arrow.up.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                } label: {
                    Label {
                        Text(title)
                            .foregroundStyle(.primary)
                    } icon: {
                        SettingsIcon(symbol: symbol, color: color)
                    }
                }
            }
        }
    }

    private var incomeSummary: String {
        switch rates.payType {
        case .hourly:
            rates.hourlyRate > 0 ? "\(money(rates.hourlyRate))/hr" : ValueLabels.notSet
        case .monthly:
            rates.monthlyIncome > 0 ? "\(wholeMoney(rates.monthlyIncome))/mo" : ValueLabels.notSet
        case .biweekly:
            rates.biweeklyIncome > 0 ? "\(wholeMoney(rates.biweeklyIncome))/2 wks" : ValueLabels.notSet
        case .weekly:
            rates.weeklyIncome > 0 ? "\(wholeMoney(rates.weeklyIncome))/wk" : ValueLabels.notSet
        case .annual:
            rates.annualIncome > 0 ? "\(wholeMoney(rates.annualIncome))/yr" : ValueLabels.notSet
        }
    }

    private var deductionsSummary: String {
        rates.hasDeductions ? "\(number(rates.deduction))%" : ValueLabels.none
    }

    private var goalSummary: String {
        SessionGoal.amount(from: sessionGoalText).map { wholeMoney($0) } ?? ValueLabels.none
    }

    // MARK: - Detail pages

    @ViewBuilder
    private func pane(_ pane: Pane) -> some View {
        switch pane {
        case .currency:
            paneForm("Currency") {
                Section {
                    wheelRow(
                        "Currency Symbol",
                        value: currencySymbol,
                        isExpanded: $showsCurrencyWheel,
                        selection: $currencySymbol,
                        options: Money.symbols,
                        label: { $0 }
                    )
                } footer: {
                    Text("Symbol only — amounts aren't converted.")
                }
                .listRowBackground(RowBackground())
                .disabled(isLocked)
                .onChange(of: isLocked) { _, locked in
                    if locked { showsCurrencyWheel = false }
                }
            }
        case .income:
            paneForm("Income") {
                Section {
                    // Each type keeps its own stored values; switching never clears the other.
                    // A collapsed row that opens an inline wheel (five types are long for a menu).
                    wheelRow(
                        "Income Type",
                        value: PayType(stored: incomeType).title,
                        isExpanded: $showsPayTypeWheel,
                        selection: $incomeType,
                        options: PayType.displayOrder.map(\.rawValue),
                        label: { PayType(stored: $0).title }
                    )

                    switch PayType(stored: incomeType) {
                    case .hourly:
                        valueRow("Hourly Rate", placeholder: "28", unit: "\(currencySymbol)/hr", text: $hourlyRateText, field: .hourlyRate)
                    case .monthly:
                        valueRow("Monthly Income", placeholder: "4000", unit: "\(currencySymbol)/mo", text: $monthlyIncomeText, field: .monthlyIncome)
                        valueRow("Hours / Day", placeholder: "8", unit: "hrs", text: $hoursPerDayText, field: .hoursPerDay)
                        valueRow("Days / Month", placeholder: "22", unit: "days", text: $daysPerMonthText, field: .daysPerMonth)
                    case .biweekly:
                        valueRow("Bi-weekly Pay", placeholder: "3200", unit: "\(currencySymbol)/2 wks", text: $biweeklyIncomeText, field: .biweeklyIncome)
                        valueRow("Hours / Day", placeholder: "8", unit: "hrs", text: $hoursPerDayText, field: .hoursPerDay)
                        valueRow("Days / 2 Weeks", placeholder: "10", unit: "days", text: $daysPerBiweeklyText, field: .daysPerBiweekly)
                    case .weekly:
                        valueRow("Weekly Pay", placeholder: "1600", unit: "\(currencySymbol)/wk", text: $weeklyIncomeText, field: .weeklyIncome)
                        valueRow("Hours / Day", placeholder: "8", unit: "hrs", text: $hoursPerDayText, field: .hoursPerDay)
                        valueRow("Days / Week", placeholder: "5", unit: "days", text: $daysPerWeekText, field: .daysPerWeek)
                    case .annual:
                        valueRow("Annual Salary", placeholder: "83200", unit: "\(currencySymbol)/yr", text: $annualIncomeText, field: .annualIncome)
                        valueRow("Hours / Day", placeholder: "8", unit: "hrs", text: $hoursPerDayText, field: .hoursPerDay)
                        valueRow("Days / Year", placeholder: "260", unit: "days", text: $daysPerYearText, field: .daysPerYear)
                    }
                } footer: {
                    Text(PayType(stored: incomeType) == .annual
                         ? "260 days is 52 weeks × 5. Changes only affect upcoming sessions."
                         : "Changes only affect upcoming sessions.")
                }
                .listRowBackground(RowBackground())
                .disabled(isLocked)
                // Starting the meter locks inputs; close the wheel too.
                .onChange(of: isLocked) { _, locked in
                    if locked { showsPayTypeWheel = false }
                }

                rateSection
            }
        case .deductions:
            paneForm("Deductions") {
                Section {
                    valueRow("Deductions", placeholder: "Optional", unit: "%", text: $taxRateText, field: .deductions)
                } footer: {
                    Text("One combined % for tax and withholdings. Blank shows your gross rate. Changes only affect upcoming sessions.")
                }
                .listRowBackground(RowBackground())
                .disabled(isLocked)
            }
        case .sessionGoal:
            paneForm("Session Goal") {
                Section {
                    valueRow("Goal", placeholder: "Optional", unit: currencySymbol, text: $sessionGoalText, field: .sessionGoal)
                } footer: {
                    Text("Shown as a progress bar on the Meter and Lock Screen. Leave blank for open goal.")
                }
                .listRowBackground(RowBackground())
                .disabled(isLocked)
            }
        }
    }

    /// Shared page chrome: status line, navy background, keyboard handling.
    private func paneForm<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        let sections = content()
        return ScrollViewReader { proxy in
            Form {
                // Split view shows the status once, in the sidebar; pushed pages repeat it.
                if !isSplit {
                    statusSection
                }
                sections
            }
            .scrollContentBackground(.hidden)
            .contentMargins(.bottom, bottomScrollMargin, for: .scrollContent)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: focusedField) { _, field in
                guard let field else { return }
                // Typing a value closes the Income Type wheel.
                showsPayTypeWheel = false
                // iOS only lifts the field to just above the keyboard, where the floating Done
                // button covers it; wait for the keyboard, then center the field instead.
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    withAnimation(.easeInOut(duration: 0.25)) {
                        proxy.scrollTo(field, anchor: .center)
                    }
                }
            }
        }
        .background { ScreenBackground().ignoresSafeArea() }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                // System confirm style (checkmark); iOS draws and places it on the keyboard.
                Button(role: .confirm) {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil,
                        from: nil,
                        for: nil
                    )
                }
            }
        }
    }

    // MARK: - Status

    /// Running: inputs are locked. Paused: edits are allowed and apply from the next Resume.
    @ViewBuilder
    private var statusSection: some View {
        switch timerStore.state {
        case .running:
            lockedCard
        case .paused:
            statusRow("Paused — changes apply when you resume.", systemImage: "pause.circle.fill")
        case .idle:
            EmptyView()
        }
    }

    /// Running: an amber card so it can't be missed, but calm (no red, no alert).
    private var lockedCard: some View {
        Section {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "lock.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.orange)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Locked while running")
                        .font(.subheadline.weight(.semibold))
                    Text("Pause the meter to edit. Changes apply when you resume.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
            .listRowBackground(tintedRowBackground(Color.orange.opacity(colorScheme == .dark ? 0.2 : 0.14)))
        }
    }

    /// Income still missing ("Set Up Later" in onboarding): an orange row at the top that opens
    /// Income on the first missing field. Hidden while running (inputs are locked then).
    @ViewBuilder
    private var finishSetupSection: some View {
        if !rates.isIncomeSet && !isLocked {
            Section {
                Button {
                    openIncomeSetup()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.orange)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Finish Setting Up")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("Add your income so the meter can count.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowBackground(tintedRowBackground(Color.orange.opacity(colorScheme == .dark ? 0.2 : 0.14)))
            }
        }
    }

    private func openIncomeSetup() {
        let field = rates.missingFields.first?.settingsField ?? .hourlyRate
        selection = .income
        Task {
            // Wait for the Income page to appear before focusing its field.
            try? await Task.sleep(for: .milliseconds(550))
            focusedField = field
        }
    }

    private func statusRow(_ text: String, systemImage: String) -> some View {
        Section {
            Label(text, systemImage: systemImage)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .listRowBackground(statusRowBackground)
        }
    }

    /// Sidebar rows draw plain fills with square corners, so status cards there get rounded ones.
    private let sidebarCardShape = RoundedRectangle(cornerRadius: 22, style: .continuous)

    /// Tinted row fill; a rounded card in the split sidebar.
    @ViewBuilder
    private func tintedRowBackground(_ color: Color) -> some View {
        if isSplit {
            sidebarCardShape.fill(color)
        } else {
            color
        }
    }

    /// The Paused line's fill; a rounded card in the split sidebar.
    @ViewBuilder
    private var statusRowBackground: some View {
        if isSplit {
            RowBackground().clipShape(sidebarCardShape)
        } else {
            RowBackground()
        }
    }

    // MARK: - Rate breakdown

    /// The rate math, one row per step, on a soft green accent. Read-only; a divider in the header
    /// separates it from the editable Income rows.
    private var rateSection: some View {
        let rates = rates
        return Section {
            if rates.grossHourly <= 0 {
                Text("Enter your income above to see your rate.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                rateRows(rates)
            }
        } header: {
            // Divider between what you type (above) and what we work out (below).
            VStack(alignment: .leading, spacing: 18) {
                Divider()
                Text("How We Estimate Your Rate")
            }
            .padding(.top, 8)
        } footer: {
            if rates.grossHourly > 0 {
                Text("Calculated from the values above.")
            }
        }
        .listRowBackground(Color.green.opacity(colorScheme == .dark ? 0.16 : 0.12))
    }

    /// One row per step of the rate math.
    @ViewBuilder
    private func rateRows(_ rates: RateCalculator) -> some View {
        switch rates.payType {
        case .hourly:
            rateRow("Hourly rate you entered", "\(money(rates.grossHourly))/hr")
        case .monthly:
            rateRow("Monthly income you entered", wholeMoney(rates.monthlyIncome))
            rateRow(
                "Hours in a month",
                "\(number(rates.daysPerMonth)) × \(number(rates.hoursPerDay)) = \(number(rates.periodHours)) hrs"
            )
            rateRow("Gross hourly rate", "\(money(rates.grossHourly))/hr")
        case .biweekly:
            rateRow("Bi-weekly pay you entered", wholeMoney(rates.biweeklyIncome))
            rateRow(
                "Hours in two weeks",
                "\(number(rates.daysPerBiweekly)) × \(number(rates.hoursPerDay)) = \(number(rates.periodHours)) hrs"
            )
            rateRow("Gross hourly rate", "\(money(rates.grossHourly))/hr")
        case .weekly:
            rateRow("Weekly pay you entered", wholeMoney(rates.weeklyIncome))
            rateRow(
                "Hours in a week",
                "\(number(rates.daysPerWeek)) × \(number(rates.hoursPerDay)) = \(number(rates.periodHours)) hrs"
            )
            rateRow("Gross hourly rate", "\(money(rates.grossHourly))/hr")
        case .annual:
            rateRow("Annual salary you entered", wholeMoney(rates.annualIncome))
            rateRow(
                "Hours in a year",
                "\(number(rates.daysPerYear)) × \(number(rates.hoursPerDay)) = \(number(rates.periodHours)) hrs"
            )
            rateRow("Gross hourly rate", "\(money(rates.grossHourly))/hr")
        }

        if rates.hasDeductions {
            rateRow(
                "Less deductions (\(number(rates.deduction))%)",
                "−\(money(rates.grossHourly - rates.netHourly))/hr"
            )
        }

        rateRow(
            rates.hasDeductions ? "Take-home rate" : "Gross rate",
            "\(money(rates.netHourly))/hr",
            isResult: true
        )
        rateRow("Per second", "\(Money.string(rates.netPerSecond, symbol: currencySymbol, fractionDigits: 4...4))/sec")

        if rates.payType == .hourly {
            rateRow("Per 8-hour day", money(rates.netHourly * 8))
        }
    }

    private func rateRow(_ label: String, _ value: String, isResult: Bool = false) -> some View {
        LabeledContent {
            Text(value)
                .monospacedDigit()
                .foregroundStyle(isResult ? .green : .secondary)
                .fontWeight(isResult ? .bold : .regular)
        } label: {
            Text(label)
                .fontWeight(isResult ? .bold : .regular)
        }
    }

    // MARK: - Rows

    /// A choice row like Calendar's date rows: the current value in the tint colour (gray while
    /// locked) says it can be changed; tapping the row opens an inline wheel under it.
    @ViewBuilder
    private func wheelRow<Value: Hashable>(
        _ title: String,
        value: String,
        isExpanded: Binding<Bool>,
        selection: Binding<Value>,
        options: [Value],
        label: @escaping (Value) -> String
    ) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.25)) { isExpanded.wrappedValue.toggle() }
        } label: {
            LabeledContent(title) {
                Text(value)
                    .foregroundStyle(isLocked ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows the choices")

        if isExpanded.wrappedValue {
            Picker(title, selection: selection) {
                ForEach(options, id: \.self) { option in
                    Text(label(option)).tag(option)
                }
            }
            .pickerStyle(.wheel)
            .labelsHidden()
        }
    }

    /// Settings-style editable row: label on the left, right-aligned value and gray unit on the right.
    /// Tapping anywhere on the row focuses the field.
    private func valueRow(_ title: String, placeholder: String, unit: String, text: Binding<String>, field: Field) -> some View {
        LabeledContent(title) {
            HStack(spacing: 6) {
                TextField(placeholder, text: text)
                    .focused($focusedField, equals: field)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                Text(unit)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { focusedField = field }
        .id(field)
    }

    // MARK: - Formatting

    private func money(_ value: Double) -> String {
        Money.string(value, symbol: currencySymbol)
    }

    /// `$4,000` — no forced decimals for whole amounts.
    private func wholeMoney(_ value: Double) -> String {
        Money.string(value, symbol: currencySymbol, fractionDigits: 0...2)
    }

    private func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }
}

/// White SF Symbol on a colored rounded square, like the icons in the Settings app.
private struct SettingsIcon: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 29, height: 29)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

#Preview {
    SettingsView()
        .environment(SalaryTimerStore(restoresSession: false))
        .environment(SettingsRouter())
}
