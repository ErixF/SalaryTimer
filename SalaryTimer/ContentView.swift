//
//  ContentView.swift
//  SalaryTimer
//
//  Created by Eric Feng on 5/20/25.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    // MARK: - Persisted income settings (owned by the Profile tab)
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
    @AppStorage(ProfileKeys.superMinimalLandscape) private var superMinimalLandscape = false

    /// Set after the first successful Stop & Archive / Archive & Reset; hides the first-use hint for good.
    @AppStorage(ProfileKeys.hasArchived) private var hasArchived = false
    /// Set the first time the user confirms Stop & Archive; after that it archives without asking.
    @AppStorage(ProfileKeys.hasConfirmedStop) private var hasConfirmedStop = false
    #if HIDDEN_TOOLS_1
    /// Only Hidden Tools uses it here (Show Onboarding / Reset App); onboarding reads its own copy.
    @AppStorage(ProfileKeys.hasSeenWelcome) private var hasSeenWelcome = false
    #endif

    /// Set by Alternative Look's Home, which has no menu: adds a Settings button to the side bar.
    var onOpenSettings: (@MainActor () -> Void)? = nil

    // MARK: - Local UI state
    #if HIDDEN_TOOLS_1
    @State private var showsHiddenTools = false
    #endif
    /// True when iOS presents bars on the side (Duo outer display, Duo inner landscape).
    /// The action buttons then move into the side bar.
    /// Where iOS prefers a vertical bar in this context (`nil` = none).
    @Environment(\.toolbarVerticalEdge) private var verticalEdge
    /// The wider of the Meter's leading/trailing safe-area insets; a side bar adds its width (~84pt).
    @State private var sideInset: CGFloat = 0
    private let minimumSideBarInset: CGFloat = 44

    /// True when iOS presents bars vertically on the side (Duo outer display, Duo inner landscape).
    /// Computed on every render rather than stored: a stored copy went stale when switching from
    /// the outer to the inner display (both signals said "side bar", the copy stayed false until a
    /// rotation). Side insets only count at regular height: iPhone landscape (the black meter) has
    /// Dynamic Island insets on both sides but no side bar.
    private var barsOnSide: Bool {
        verticalEdge != nil || (verticalSizeClass != .compact && sideInset >= minimumSideBarInset)
    }
    #if HIDDEN_TOOLS_1
    @State private var resetTapCount = 0
    @State private var lastResetTapDate: Date? = nil
    #endif
    @State private var titleIndex = 0
    @State private var toastMessage: String? = nil
    @State private var toastTask: Task<Void, Never>? = nil
    /// Start gate: income fields that were empty when Start/Resume was tapped.
    @State private var missingFields: [RateCalculator.MissingIncomeField] = []
    @State private var showsStartGate = false
    /// Running → Stop & Archive asks the first time (anchored to the button, like Photos' Delete Photo).
    @State private var confirmsStop = false
    /// Undo for the "Saved to Records" toast; cleared when the toast goes away.
    @State private var toastUndo: (@MainActor () -> Void)? = nil

    @Environment(\.modelContext) private var modelContext
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(SalaryTimerStore.self) private var timerStore
    @Environment(SettingsRouter.self) private var settingsRouter
    @Query(sort: \SalarySession.endDate, order: .reverse) private var sessions: [SalarySession]

    /// Fixed slot above the buttons so the hint never moves them.
    private let hintSlotHeight: CGFloat = 34
    /// Minimum gap between the top screen edge and the state chip when there's no status bar above it.
    private let minimumTopClearance: CGFloat = 32
    /// Gap between the hero and the info cards when the column is centered (side-bar layouts).
    private let sideBarHeroGap: CGFloat = 70
    /// Wide portrait (Duo inner display, iPad): cap the column and enlarge the hero text.
    private let wideColumnMaxWidth: CGFloat = 640
    private let wideButtonMaxWidth: CGFloat = 440
    private let wideHeroScale: CGFloat = 1.35
    /// Breathing room between the content and the fold when the inner display is half open.
    private let foldClearance: CGFloat = 20

    /// Wide portrait gets the "bigger iPhone" treatment; side-bar layouts keep normal sizes.
    private var isWidePortrait: Bool { horizontalSizeClass == .regular && !barsOnSide }
    private var heroScale: CGFloat { isWidePortrait ? wideHeroScale : 1 }
    /// Hero sizes scale with Dynamic Type (capped at XXX Large here) and with `heroScale`.
    @ScaledMetric(relativeTo: .largeTitle) private var amountSize: CGFloat = 64
    @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 22
    /// Two lines of the title, reserved so 1- and 2-line titles don't shift the layout.
    @ScaledMetric(relativeTo: .title2) private var titleSlotHeight: CGFloat = 58
    @ScaledMetric(relativeTo: .body) private var timerSize: CGFloat = 17
    @ScaledMetric(relativeTo: .footnote) private var rateSize: CGFloat = 13
    private let toastDuration: Duration = .milliseconds(2600)
    private let undoToastDuration: Duration = .seconds(5)
    private let titleOptions = [
        "Getting Paid to Exist",
        "Clocking In to Breathe",
        "Paid to Occupy Space",
        "Being Alive\nBilled in Seconds",
        "Money Printer:\nWarm-Up Mode",
        "Clock In, Mind Out",
        "Touching Fish Bro",
        "Initiate Bare Minimum Wealth",
        "Money O’Clock",
        "Being Alive, Professionally",
        "Professional Breathing Session"
    ]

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

    /// Net earning per second: the locked segment rate while running, otherwise the Profile rate
    /// (which is what the next Start/Resume will use).
    private var earningPerSecond: Double {
        timerStore.isRunning ? timerStore.segmentNetPerSecond : rates.netPerSecond
    }

    private var state: MeterState { timerStore.state }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ZStack {
                    AmbientBackground(state: state)
                        .ignoresSafeArea()


                    // Toast sits at the top; when half-folded in landscape, over the left half so
                    // it never floats on the hinge. Kept above the Meter content (the state chip
                    // sits at the same height and would otherwise cover it).
                    toast
                        .frame(width: geo.verticalFold.map { max(0, $0.minX) })
                        .frame(maxWidth: .infinity, maxHeight: .infinity,
                               alignment: geo.verticalFold == nil ? .top : .topLeading)
                        .zIndex(1)


                    // Values are derived from timestamps, so a 1s timeline is all the ticking needed.
                    TimelineView(.periodic(from: .now, by: 1)) { timeline in
                        // Phone-style landscape (incl. Duo outer display) gets the black minimal
                        // meter; every other size, including the Duo inner display and iPad, does not.
                        if verticalSizeClass == .compact {
                            landscapeLayout(width: geo.size.width, now: timeline.date)
                        } else {
                            if let fold = geo.horizontalFold, !barsOnSide {
                                foldedPortraitLayout(now: timeline.date, size: geo.size, fold: fold, topInset: geo.safeAreaInsets.top)
                            } else if let fold = geo.verticalFold {
                                foldedLandscapeLayout(now: timeline.date, size: geo.size, fold: fold)
                            } else {
                                portraitLayout(now: timeline.date, height: geo.size.height, topInset: geo.safeAreaInsets.top)
                            }
                        }
                    }
                }
            }
            // Re-read on every display switch, fold and rotation.
            .onGeometryChange(for: CGFloat.self) { proxy in
                max(proxy.safeAreaInsets.leading, proxy.safeAreaInsets.trailing)
            } action: { inset in
                sideInset = inset
            }
            .toolbar {
                if barsOnSide && verticalSizeClass != .compact {
                    sideBarActions
                }
                if let onOpenSettings {
                    ToolbarItem(placement: .bottomBar) {
                        Button("Settings", systemImage: "gearshape") { onOpenSettings() }
                    }
                }
            }
            #if HIDDEN_TOOLS_1
            .sheet(isPresented: $showsHiddenTools) {
                HiddenToolsSheet(
                    hasArchived: $hasArchived,
                    hasSeenWelcome: $hasSeenWelcome,
                    hasConfirmedStop: $hasConfirmedStop,
                    onResetApp: { resetApp() }
                )
            }
            #endif
            // Undo only applies to the record just saved; starting again retires it.
            .onChange(of: state) { _, newState in
                guard newState != .idle, toastUndo != nil else { return }
                toastTask?.cancel()
                withAnimation(.easeInOut(duration: 0.3)) {
                    toastMessage = nil
                    toastUndo = nil
                }
            }
            .alert("Set your income first", isPresented: $showsStartGate) {
                Button(startGateSetTitle) {
                    if let first = missingFields.first { openSettings(for: first) }
                }
                Button("Start Anyway") { timerStore.start() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(startGateMessage)
            }
        }
    }

    // MARK: - Portrait

    /// `topInset` is the top safe area. On the Duo outer display the status bar sits on the side,
    /// so the top inset is near zero and the content needs its own breathing room.
    private func portraitLayout(now: Date, height: CGFloat, topInset: CGFloat) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                // Side-bar and wide-portrait layouts center the column so the middle isn't hollow
                // (wide portrait keeps its button at the bottom).
                if barsOnSide || isWidePortrait {
                    Spacer(minLength: 0)
                }

                VStack(spacing: 12) {
                    StateChip(state: state)
                    screenTitle
                }

                heroSection(now: now)
                    .padding(.top, 22)

                infoCards(now: now)
                    .padding(.top, barsOnSide ? sideBarHeroGap : 18)

                if barsOnSide {
                    // Buttons live in the side bar; only the notice or hint stays in the content.
                    hintSlot(alignment: .topLeading)
                        .padding(.top, 12)
                    Spacer(minLength: 0)
                } else {
                    Spacer(minLength: 18)

                    controlSection
                }
            }
            .frame(maxWidth: isWidePortrait ? wideColumnMaxWidth : .infinity)
            .padding(.horizontal, 20)
            .padding(.top, max(8, minimumTopClearance - topInset))
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity)
            .frame(minHeight: height)
        }
        .scrollBounceBehavior(.basedOnSize)
        // The meter is a single-screen dashboard; past XXX Large the cards push the
        // controls under the tab bar, so text stops growing there.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    // MARK: - Folded portrait

    /// Half-open inner display: chip and title stay at the top, the hero moves up to sit just
    /// above the fold, and the info cards and button move down below it.
    private func foldedPortraitLayout(now: Date, size: CGSize, fold: CGRect, topInset: CGFloat) -> some View {
        let topPadding = max(8, minimumTopClearance - topInset)
        let upperHeight = max(0, fold.minY - foldClearance - topPadding)
        let lowerHeight = max(0, size.height - fold.maxY - foldClearance - 16)

        return VStack(spacing: 0) {
            VStack(spacing: 0) {
                VStack(spacing: 12) {
                    StateChip(state: state)
                    screenTitle
                }
                Spacer(minLength: 12)
                heroSection(now: now)
            }
            .frame(height: upperHeight)

            Color.clear
                .frame(height: fold.height + foldClearance * 2)

            VStack(spacing: 0) {
                infoCards(now: now)
                Spacer(minLength: 12)
                controlSection
            }
            .frame(height: lowerHeight)
        }
        .frame(maxWidth: wideColumnMaxWidth)
        .padding(.horizontal, 20)
        .padding(.top, topPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// Half-open inner display in landscape: the hero on the left half, the info cards on the
    /// right half, the fold clear between them. Buttons stay in the side bar.
    private func foldedLandscapeLayout(now: Date, size: CGSize, fold: CGRect) -> some View {
        let leftWidth = max(0, fold.minX - foldClearance)
        let rightWidth = max(0, size.width - fold.maxX - foldClearance)

        return HStack(spacing: 0) {
            VStack(spacing: 12) {
                StateChip(state: state)
                screenTitle
                heroSection(now: now)
                    .padding(.top, 10)
            }
            .padding(.horizontal, 20)
            .frame(width: leftWidth)

            Color.clear
                .frame(width: fold.width + foldClearance * 2)

            VStack(spacing: 0) {
                infoCards(now: now)
                hintSlot(alignment: .topLeading)
                    .padding(.top, 12)
            }
            .padding(.horizontal, 20)
            .frame(width: rightWidth)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// Two captioned groups, used by every portrait and side-bar layout: this session (detail
    /// card + goal card), then what's already in Records (Today so far / Last session).
    private func infoCards(now: Date) -> some View {
        VStack(spacing: 0) {
            sectionCaption(state == .idle ? "Next session" : "This session")

            detailCard(now: now)
                .padding(.top, 6)

            if let goal = SessionGoal.amount(from: sessionGoalText) {
                GoalCard(
                    earned: timerStore.netEarned(at: now),
                    goal: goal,
                    state: state,
                    format: { amountText($0) }
                )
                .padding(.top, 10)
            }

            sectionCaption("From Records")
                .padding(.top, 18)

            statsRow
                .padding(.top, 6)
        }
    }

    /// Small uppercase label above a card group.
    private func sectionCaption(_ text: String) -> some View {
        Text(text)
            .font(AppFont.label)
            .tracking(AppFont.labelTracking)
            .textCase(.uppercase)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
            .accessibilityAddTraits(.isHeader)
    }

    private var screenTitle: some View {
        Text(titleOptions[titleIndex])
            .font(.system(size: titleSize * heroScale, weight: .bold, design: .rounded))
            .foregroundStyle(.primary)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.72)
            // Reserve two lines so cycling between 1- and 2-line titles doesn't shift the layout.
            .frame(maxWidth: .infinity, minHeight: titleSlotHeight * heroScale, alignment: .center)
            .contentShape(Rectangle())
            .contentTransition(.opacity)
            .onTapGesture {
                withAnimation(.easeInOut(duration: 0.2)) {
                    titleIndex = (titleIndex + 1) % titleOptions.count
                }
            }
    }

    private func heroSection(now: Date) -> some View {
        let amount = timerStore.netEarned(at: now)
        return VStack(spacing: 4) {
            Text(elapsedClockText(timerStore.elapsed(at: now)))
                .font(.system(size: timerSize * heroScale, weight: .semibold))
                .tracking(1.2)
                .monospacedDigit()
                .foregroundStyle(.secondary)

            // Beta builds (HIDDEN_TOOLS = 1): 10 quick taps on the amount open Hidden Tools (works
            // in every layout except the black landscape view, where a tap shows/hides its button).
            // App Store builds (HIDDEN_TOOLS = 0) have no tap handler at all.
            Text(amountText(amount))
                .font(.system(size: amountSize * heroScale, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.primary)
                .contentTransition(.numericText(value: amount))
                .animation(.snappy, value: amount)
                #if HIDDEN_TOOLS_1
                .contentShape(Rectangle())
                .onTapGesture(perform: registerHiddenResetTap)
                #endif

            // Quiet supporting line; the amount above is the only loud element.
            Text(ValueLabels.perSecond(earningPerSecond, symbol: currencySymbol))
                .font(.system(size: rateSize * heroScale, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func detailCard(now: Date) -> some View {
        let netHourly = earningPerSecond * 3600
        // Always two lines, so starting or stopping never changes the card's height.
        return VStack(alignment: .leading, spacing: 5) {
            if let start = timerStore.sessionStartDate {
                Text("Started \(start.formatted(.dateTime.hour().minute().second()))")
            } else {
                Text("Not started yet")
                    .foregroundStyle(.tertiary)
            }
            Group {
                if netHourly <= 0 {
                Text(ValueLabels.noIncome)
            } else if rates.hasDeductions {
                Text("Take-home \(amountText(netHourly))/hr after \(ValueLabels.deductions(rates.deduction))")
            } else {
                Text("Gross \(amountText(netHourly))/hr — \(ValueLabels.noDeductions.lowercased())")
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.leading)
        // Leading, like the goal card and tiles around it.
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentCard(cornerRadius: 16)
    }

    private var statsRow: some View {
        let calendar = Calendar.current
        let today = sessions.filter { calendar.isDateInToday($0.endDate) }
        let todayTotal = today.reduce(0) { $0 + $1.totalEarned }
        let last = sessions.first

        return HStack(spacing: 10) {
            StatTile(
                label: "Today so far",
                value: amountText(todayTotal),
                detail: ValueLabels.sessions(today.count)
            )
            StatTile(
                label: "Last session",
                value: last.map { amountText($0.totalEarned) } ?? "—",
                detail: last.map {
                    "\(SessionFormatters.duration($0.duration)) · \($0.endDate.formatted(date: .omitted, time: .shortened))"
                } ?? ValueLabels.noSessionsYet
            )
        }
    }

    // MARK: - Controls

    /// Idle = Start. Running = Pause + Stop & Archive (asks first). Paused = Resume + Archive & Reset.
    /// The hint slot is always present so buttons sit at the same height in every state.
    private var controlSection: some View {
        VStack(spacing: 0) {
            hintSlot(alignment: .bottom)
                .padding(.bottom, 7)

            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    switch state {
                    case .idle:
                        meterButton("Start", systemImage: "play.fill", prominentTint: .blue) {
                            attemptStart()
                        }
                    case .running:
                        meterButton("Pause", systemImage: "pause.fill", prominentTint: .orange) {
                            timerStore.pause()
                        }
                        meterButton("Stop & Archive", systemImage: "stop.fill") {
                            requestStop()
                        }
                        .modifier(StopConfirmation(isPresented: $confirmsStop, onConfirm: { confirmStop() }))
                    case .paused:
                        meterButton("Resume", systemImage: "play.fill", prominentTint: .green) {
                            attemptStart()
                        }
                        meterButton("Archive & Reset", systemImage: "archivebox.fill") {
                            stopAndArchive()
                        }
                    }
                }
                // Wide portrait: the button row is narrower than the cards, centered.
                .frame(maxWidth: isWidePortrait ? wideButtonMaxWidth : .infinity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state)
    }

    /// Fixed-height slot for the setup notice (wins) or the first-use hint, so nothing moves when
    /// either appears. Centred over the buttons; leading under the cards in side-bar layouts.
    private func hintSlot(alignment: Alignment) -> some View {
        ZStack(alignment: alignment) {
            if showsSetupNotice {
                setupNotice
            } else if showsFirstUseHint {
                firstUseHint(leading: alignment != .bottom)
            }
        }
        .frame(maxWidth: .infinity, minHeight: hintSlotHeight, maxHeight: hintSlotHeight, alignment: alignment)
    }

    /// Until the first archive, while there's a session to save.
    private var showsFirstUseHint: Bool { state != .idle && !hasArchived }

    private func firstUseHint(leading: Bool) -> some View {
        Text(state == .running
             ? "“Stop & Archive” saves this session to Records and resets the meter."
             : "“Archive & Reset” saves this session to Records and resets the meter.")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(leading ? .leading : .center)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
    }

    /// Action buttons as side-bar toolbar items. Each has a title and a symbol, which iOS needs
    /// to present an item vertically (it shows the symbol on the side, the title in overflow).
    @ToolbarContentBuilder
    private var sideBarActions: some ToolbarContent {
        if state == .idle {
            ToolbarItem(placement: .primaryAction) {
                Button("Start", systemImage: "play.fill") { attemptStart() }
                    .buttonStyle(.glassProminent)
                    .tint(.blue)
            }
        } else if state == .running {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Pause", systemImage: "pause.fill") { timerStore.pause() }
                    .buttonStyle(.glassProminent)
                    .tint(.orange)
                Button("Stop & Archive", systemImage: "stop.fill") { requestStop() }
                    .modifier(StopConfirmation(isPresented: $confirmsStop, onConfirm: { confirmStop() }))
            }
        } else {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Resume", systemImage: "play.fill") { attemptStart() }
                    .buttonStyle(.glassProminent)
                    .tint(.green)
                Button("Archive & Reset", systemImage: "archivebox.fill") { stopAndArchive() }
            }
        }
    }

    /// Glass button; pass `prominentTint` for the primary action of a state.
    @ViewBuilder
    private func meterButton(
        _ title: String,
        systemImage: String,
        prominentTint: Color? = nil,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let button = Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 30)
        }
        .controlSize(.large)

        if let prominentTint {
            button
                .buttonStyle(.glassProminent)
                .tint(prominentTint)
        } else {
            button
                .buttonStyle(.glass)
        }
    }

    // MARK: - Income check

    private var showsSetupNotice: Bool { state == .idle && !rates.isIncomeSet }

    /// Idle with no income: one tappable line that jumps to the first missing field.
    private var setupNotice: some View {
        Button {
            if let first = rates.missingFields.first { openSettings(for: first) }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(.orange)
                Text("Set your income to start the meter")
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Start/Resume right away when the income is set; otherwise ask first. Landscape skips this:
    /// its only action is the button (Start Anyway behaviour).
    private func attemptStart() {
        let missing = rates.missingFields
        if missing.isEmpty {
            timerStore.start()
        } else {
            missingFields = missing
            showsStartGate = true
        }
    }

    private func openSettings(for field: RateCalculator.MissingIncomeField) {
        settingsRouter.open(.income(focusing: field.settingsField))
    }

    private var startGateSetTitle: String {
        missingFields.count == 1 ? "Set \(missingFields[0].title)" : "Set Up Income"
    }

    private var startGateMessage: String {
        let zero = amountText(0)
        if missingFields.count == 1 {
            return "\(missingFields[0].title) isn't set. The meter would stay at \(zero)."
        }
        let titles = missingFields.map(\.title).formatted(.list(type: .and))
        return "\(titles) aren't set. The meter would stay at \(zero)."
    }

    /// Stop & Archive while Running: asks only until the user has confirmed once.
    private func requestStop() {
        if hasConfirmedStop {
            stopAndArchive()
        } else {
            confirmsStop = true
        }
    }

    /// The first confirmation is remembered; cancelling leaves it unset so it asks again.
    private func confirmStop() {
        hasConfirmedStop = true
        stopAndArchive()
    }

    /// Stop & Archive (Running) or Archive & Reset (Paused).
    private func stopAndArchive() {
        guard let archived = timerStore.stopAndArchive(in: modelContext) else { return }
        hasArchived = true
        showToast("Saved to Records — \(amountText(archived.record.totalEarned))", undo: {
            timerStore.undoArchive(archived, in: modelContext)
        })
    }

    // MARK: - Toast

    @ViewBuilder
    private var toast: some View {
        if let toastMessage {
            ToastView(message: toastMessage, undo: toastUndo.map { undo in
                {
                    toastTask?.cancel()
                    undo()
                    withAnimation(.easeInOut(duration: 0.3)) {
                        self.toastMessage = nil
                        toastUndo = nil
                    }
                }
            })
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    private func showToast(_ message: String, undo: (@MainActor () -> Void)? = nil) {
        toastTask?.cancel()
        withAnimation(.spring(duration: 0.35)) {
            toastMessage = message
            toastUndo = undo
        }
        toastTask = Task {
            // Long enough to reach Undo.
            try? await Task.sleep(for: undo == nil ? toastDuration : undoToastDuration)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.3)) {
                toastMessage = nil
                toastUndo = nil
            }
        }
    }

    // MARK: - Landscape

    private func landscapeLayout(width: CGFloat, now: Date) -> some View {
        let earned = timerStore.netEarned(at: now)
        return LandscapeMeter(
            state: state,
            isSuperMinimal: superMinimalLandscape,
            amountText: amountText(earned),
            elapsedText: elapsedClockText(timerStore.elapsed(at: now)),
            showsElapsed: width > 700,
            rateText: ValueLabels.rateSummary(hourly: earningPerSecond * 3600, symbol: currencySymbol),
            goal: SessionGoal.amount(from: sessionGoalText),
            earned: earned,
            goalText: { Money.string($0, symbol: currencySymbol, fractionDigits: 0...2) },
            onPrimaryAction: {
                // Landscape's only action; no Start gate here (everything else needs portrait).
                if state == .running {
                    timerStore.pause()
                } else {
                    timerStore.start()
                }
            }
        )
    }

    // MARK: - Formatting

    /// `MM:SS`, or `H:MM:SS` once past an hour.
    private func elapsedClockText(_ elapsed: TimeInterval) -> String {
        let totalSeconds = max(0, Int(elapsed))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private func amountText(_ amount: Double) -> String {
        Money.string(amount, symbol: currencySymbol)
    }

    // MARK: - Hidden reset

    #if HIDDEN_TOOLS_1
    #warning("HIDDEN_TOOLS is 1: beta build. Do not submit it to the App Store.")

    private func registerHiddenResetTap() {
        let now = Date()
        if let lastResetTapDate, now.timeIntervalSince(lastResetTapDate) <= 0.8 {
            resetTapCount += 1
        } else {
            resetTapCount = 1
        }

        lastResetTapDate = now

        if resetTapCount >= 10 {
            resetTapCount = 0
            lastResetTapDate = nil
            showsHiddenTools = true
        }
    }

    /// Saves any metered time, resets the meter, clears the income, deductions and goal, and
    /// re-arms the Welcome sheet and the Stop confirmation. Currency and display toggles stay.
    private func resetApp() {
        timerStore.resetAll(in: modelContext)
        incomeType = 0
        hourlyRateText = ""
        monthlyIncomeText = ""
        taxRateText = ""
        hoursPerDayText = ""
        daysPerMonthText = ""
        biweeklyIncomeText = ""
        daysPerBiweeklyText = ""
        weeklyIncomeText = ""
        daysPerWeekText = ""
        annualIncomeText = ""
        daysPerYearText = ""
        sessionGoalText = ""
        // The welcome screen shows again on the next launch.
        hasSeenWelcome = false
        hasConfirmedStop = false
        resetTapCount = 0
        lastResetTapDate = nil
    }
    #endif
}

// MARK: - Components

/// Stop & Archive while Running asks first. Attached to the button itself, so iOS shows it as a
/// popover anchored to that button (like Photos' Delete Photo) instead of an alert.
private struct StopConfirmation: ViewModifier {
    @Binding var isPresented: Bool
    let onConfirm: @MainActor () -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog("Stop & Archive?", isPresented: $isPresented, titleVisibility: .hidden) {
            Button("Stop & Archive", role: .destructive) { onConfirm() }
        } message: {
            Text("This will stop the meter, save this session to Records and reset the meter.")
        }
    }
}

/// Ready / Running / Paused. Only the word "Running" pulses, and not under Reduce Motion.
struct StateChip: View {
    let state: MeterState

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var title: String {
        switch state {
        case .idle: "Ready"
        case .running: "Running"
        case .paused: "Paused"
        }
    }

    private var tint: Color {
        switch state {
        case .idle: .blue
        case .running: .green
        case .paused: .orange
        }
    }

    var body: some View {
        Group {
            if state == .running && !reduceMotion {
                Text(title)
                    .phaseAnimator([1.0, 0.55]) { content, opacity in
                        content.opacity(opacity)
                    } animation: { _ in
                        .easeInOut(duration: 0.9)
                    }
            } else {
                Text(title)
            }
        }
        .font(AppFont.chip)
        .tracking(0.5)
        .textCase(.uppercase)
        .foregroundStyle(.primary)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        // Tinted Liquid Glass so the chip reads as its own layer over the matching background.
        .glassEffect(.regular.tint(tint.opacity(0.45)), in: .capsule)
        .animation(.easeInOut(duration: 0.2), value: state)
    }
}

#if HIDDEN_TOOLS_1
/// Opened by 10 quick taps on the big amount. Compiled only into beta builds (`HIDDEN_TOOLS = 1`);
/// App Store builds (`HIDDEN_TOOLS = 0`) leave it out. Stays open until closed with X.
private struct HiddenToolsSheet: View {
    @Binding var hasArchived: Bool
    @Binding var hasSeenWelcome: Bool
    @Binding var hasConfirmedStop: Bool
    let onResetApp: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsReset = false
    /// Last action taken, shown at the top since the sheet stays open until Done.
    @State private var confirmation: String?

    /// Lists tint row icons with the accent colour even for destructive buttons, so the icon is
    /// coloured explicitly to match the red text.
    private func destructiveLabel(_ title: String, systemImage: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(.red)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if let confirmation {
                    Label(confirmation, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }

                // Testing tools: shown in every build that has Hidden Tools (HIDDEN_TOOLS = 1).
                Section {
                    Button("Show First-Use Hint", systemImage: "lightbulb") {
                        hasArchived = false
                        confirmation = "First-use hint will show during the next session"
                    }
                    Button("Show Stop Confirmation Again", systemImage: "questionmark.bubble") {
                        hasConfirmedStop = false
                        confirmation = "Stop & Archive will ask again next time"
                    }
                    Button("Show Onboarding on Next Launch", systemImage: "hand.wave") {
                        hasSeenWelcome = false
                        confirmation = "Onboarding will show on next launch"
                    }
                    Button("Mark as Returning User", systemImage: "person.crop.circle.badge.checkmark") {
                        hasArchived = true
                        hasSeenWelcome = true
                        hasConfirmedStop = true
                        confirmation = "Marked as returning user"
                    }
                } header: {
                    Text("First Use")
                } footer: {
                    Text("A first-time user sees onboarding on first launch, the hint while a session is open until their first Stop & Archive, and a confirmation the first time they Stop & Archive.")
                }

                Section {
                    Button("Add Sample Records", systemImage: "plus.rectangle.on.rectangle") {
                        DebugSampleData.insert(into: modelContext)
                        confirmation = "Sample records added"
                    }
                    Button(role: .destructive) {
                        DebugSampleData.remove(from: modelContext)
                        confirmation = "Sample records removed"
                    } label: {
                        destructiveLabel("Remove Sample Records", systemImage: "minus.rectangle")
                    }
                } header: {
                    Text("Sample Data")
                } footer: {
                    Text("Removing only deletes sample records, never real sessions.")
                }

                Section {
                    Button(role: .destructive) {
                        confirmsReset = true
                    } label: {
                        destructiveLabel("Reset App", systemImage: "arrow.counterclockwise")
                    }
                } footer: {
                    Text("Saves any metered time to Records, resets the meter, clears income, deductions and goal, and shows onboarding and the Stop confirmation again.")
                }
            }
            .navigationTitle("Hidden Tools")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .alert("Reset the app?", isPresented: $confirmsReset) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    onResetApp()
                    confirmation = "App reset"
                }
            } message: {
                Text("Settings will be cleared and the welcome screen will show again. Records are kept.")
            }
        }
        .presentationDetents([.medium, .large])
        // Only Done closes it: extra fast taps on the dimmed area or a swipe won't dismiss.
        .interactiveDismissDisabled()
    }
}
#endif

/// Landscape meter on black (phone landscape, Duo outer landscape). Two looks share one button
/// (Start / Pause / Resume, bottom-right, hidden after a few seconds, tap anywhere to bring it back):
/// - statement (default): adapted from the Lock Screen Live Activity — solid state chip and rate on
///   top, elapsed time over the big amount (leading-aligned), goal bar along the bottom.
/// - super minimal (`display.superMinimalLandscape`): amount and time centred, state label top-left.
private struct LandscapeMeter: View {
    let state: MeterState
    let isSuperMinimal: Bool
    let amountText: String
    let elapsedText: String
    /// Super minimal only shows the time on wide screens.
    let showsElapsed: Bool
    let rateText: String
    let goal: Double?
    let earned: Double
    let goalText: (Double) -> String
    let onPrimaryAction: () -> Void

    @State private var showsControls = true
    @State private var hideTask: Task<Void, Never>? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let controlsVisibleDuration: Duration = .milliseconds(3500)
    /// One inset on every edge.
    private let edgeInset: CGFloat = 24
    /// The goal row keeps its height without a goal, so the hero never moves.
    private let goalRowHeight: CGFloat = 36

    private var stateTitle: String {
        switch state {
        case .idle: "Ready"
        case .running: "Running"
        case .paused: "Paused"
        }
    }

    /// Same colors as portrait: Ready blue, Running green, Paused amber.
    private var stateTint: Color {
        switch state {
        case .idle: .blue
        case .running: .green
        case .paused: .orange
        }
    }

    /// Button color for the action it performs: Start blue, Pause amber, Resume green.
    private var buttonTint: Color {
        switch state {
        case .idle: .blue
        case .running: .orange
        case .paused: .green
        }
    }

    private var buttonTitle: String {
        switch state {
        case .idle: "Start"
        case .running: "Pause"
        case .paused: "Resume"
        }
    }

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()

            if isSuperMinimal {
                superMinimalContent
            } else {
                statementContent
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if showsControls {
                hideTask?.cancel()
                withAnimation(.easeInOut(duration: 0.3)) { showsControls = false }
            } else {
                revealControls()
            }
        }
        .onAppear(perform: revealControls)
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    // MARK: Statement (default)

    private var statementContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                pulsing(
                    Text(stateTitle)
                        .font(.caption2.weight(.bold))
                        .tracking(0.8)
                        .textCase(.uppercase)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(stateTint, in: Capsule())
                )
                Spacer(minLength: 12)
                Text(rateText)
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 8)

            VStack(alignment: .leading, spacing: 0) {
                Text(elapsedText)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.7))
                Text(amountText)
                    .font(.system(size: 120, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .foregroundStyle(.white)
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 8)

            HStack(alignment: .bottom, spacing: 16) {
                goalBlock
                    .frame(maxWidth: .infinity, minHeight: goalRowHeight, alignment: .bottomLeading)
                primaryButton
            }
        }
        .padding(edgeInset)
    }

    @ViewBuilder
    private var goalBlock: some View {
        if let goal {
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: min(1, max(0, earned / goal)))
                    .progressViewStyle(.linear)
                    .tint(stateTint)
                HStack {
                    Text(goalText(0))
                    Spacer()
                    HStack(spacing: 4) {
                        Text("Goal \(goalText(goal))")
                        if earned >= goal {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                                .accessibilityLabel("Goal reached")
                        }
                    }
                }
                .font(.caption2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.7))
            }
            .accessibilityElement(children: .combine)
        } else {
            // Holds the row's width so the button stays bottom-right.
            Color.clear
                .frame(height: goalRowHeight)
                .accessibilityHidden(true)
        }
    }

    // MARK: Super minimal

    private var superMinimalContent: some View {
        VStack(spacing: 18) {
            Text(amountText)
                .font(.system(size: 150, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.35)
                .lineLimit(1)
                .foregroundStyle(.white.opacity(0.82))

            if showsElapsed {
                Text(elapsedText)
                    .font(.system(size: 36, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.82))
            }
        }
        .padding(.horizontal, edgeInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topLeading) {
            pulsing(
                Text(stateTitle)
                    .font(.system(size: 12.5, weight: .bold))
                    .tracking(0.8)
                    .textCase(.uppercase)
                    .foregroundStyle(stateTint)
            )
            .padding(edgeInset)
        }
        .overlay(alignment: .bottomTrailing) {
            primaryButton
                .padding(edgeInset)
        }
    }

    // MARK: Shared

    /// Only "Running" pulses, and not under Reduce Motion.
    @ViewBuilder
    private func pulsing(_ label: some View) -> some View {
        if state == .running && !reduceMotion {
            label.phaseAnimator([1.0, 0.55]) { content, opacity in
                content.opacity(opacity)
            } animation: { _ in
                .easeInOut(duration: 0.9)
            }
        } else {
            label
        }
    }

    private var primaryButton: some View {
        Button {
            onPrimaryAction()
            revealControls()
        } label: {
            Text(buttonTitle)
                .font(.system(size: 15, weight: .bold))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
        }
        .buttonStyle(.glassProminent)
        .tint(buttonTint)
        .controlSize(.large)
        .opacity(showsControls ? 1 : 0)
        .allowsHitTesting(showsControls)
    }

    /// Shows the button and hides it again after a few seconds of no interaction.
    private func revealControls() {
        hideTask?.cancel()
        withAnimation(.easeInOut(duration: 0.3)) { showsControls = true }
        hideTask = Task {
            try? await Task.sleep(for: controlsVisibleDuration)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.3)) { showsControls = false }
        }
    }
}

/// Session goal progress, shown only when a goal is set in Profile.
private struct GoalCard: View {
    let earned: Double
    let goal: Double
    let state: MeterState
    let format: (Double) -> String

    private var fraction: Double { min(1, max(0, earned / goal)) }
    private var isReached: Bool { earned >= goal }

    private var tint: Color {
        switch state {
        case .idle: .blue
        case .running: .green
        case .paused: .orange
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Session goal")
                    .font(AppFont.label)
                    .tracking(AppFont.labelTracking)
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Group {
                    if isReached {
                        Label("Reached \(format(goal))", systemImage: "checkmark.circle.fill")
                    } else {
                        Text("\(fraction.formatted(.percent.precision(.fractionLength(0)))) of \(format(goal))")
                    }
                }
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
            }

            ProgressView(value: fraction)
                .progressViewStyle(.linear)
                .tint(tint)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentCard(cornerRadius: 16)
        .accessibilityElement(children: .combine)
    }
}


private struct StatTile: View {
    let label: String
    let value: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(AppFont.label)
                .tracking(AppFont.labelTracking)
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
            Text(value)
                .font(AppFont.value)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, 1)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentCard(cornerRadius: 16)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Flat translucent card for content (glass is reserved for controls).
    func contentCard(cornerRadius: CGFloat) -> some View {
        background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(.primary.opacity(0.09), lineWidth: 1)
            }
    }
}

#Preview {
    RootTabView()
        .environment(SalaryTimerStore(restoresSession: false))
        .modelContainer(for: SalarySession.self, inMemory: true)
}
