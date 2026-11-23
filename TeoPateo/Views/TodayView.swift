import SwiftUI
import UIKit

struct TodayView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @EnvironmentObject private var store: TeoPateoStore
    @EnvironmentObject private var subscriptionStore: SubscriptionStore
    @State private var isNotificationsPresented = false
    @State private var tutorialTarget: TutorialTarget?
    @State private var mascotTapCount = 0
    @State private var isEncouragementVisible = false

    private let encouragement = "I'm here with you."

    var body: some View {
        GeometryReader { proxy in
            let metrics = AdaptiveScreenMetrics(
                width: proxy.size.width,
                horizontalSizeClass: horizontalSizeClass,
                dynamicTypeSize: dynamicTypeSize
            )

            ZStack {
                QuitTheme.background.ignoresSafeArea()

                ScrollViewReader { scrollProxy in
                    ScrollView {
                        content(metrics: metrics)
                            .padding(.horizontal, metrics.horizontalPadding)
                            .padding(.top, metrics.usesWideLayout ? 22 : 18)
                            .padding(.bottom, metrics.verticalPadding)
                            .frame(width: min(proxy.size.width, metrics.contentMaxWidth), alignment: .leading)
                            .frame(maxWidth: .infinity)
                    }
                    .onChange(of: tutorialTarget) { newTarget in
                        scrollToTutorialTarget(newTarget, using: scrollProxy)
                    }
                }
            }
            .frame(width: proxy.size.width)
        }
        .sheet(isPresented: $isNotificationsPresented) {
            NotificationSettingsView()
                .environmentObject(store)
                .environmentObject(subscriptionStore)
        }
        .overlayPreferenceValue(TutorialAnchorKey.self) { anchors in
            tutorialOverlay(anchors: anchors)
        }
        .task(id: mascotTapCount) {
            guard mascotTapCount > 0 else { return }
            do {
                try await Task.sleep(nanoseconds: 3_000_000_000)
                isEncouragementVisible = false
            } catch { return }
        }
        .onDisappear { isEncouragementVisible = false }
    }

    @ViewBuilder
    private func tutorialOverlay(anchors: [String: Anchor<CGRect>]) -> some View {
        if store.isTutorialActive {
            // Outer reader keeps the real safe-area insets (for card placement);
            // the inner reader spans the full screen so the dim covers everything,
            // including the pinned rescue bar, with the cut-outs in the same space.
            GeometryReader { outer in
                let safeInsets = outer.safeAreaInsets
                GeometryReader { full in
                    TutorialCoachMarks(
                        rects: anchors.reduce(into: [String: CGRect]()) { result, entry in
                            result[entry.key] = full[entry.value]
                        },
                        size: full.size,
                        safeInsets: safeInsets,
                        onDone: { store.completeTutorial() },
                        onActiveTargetChange: { tutorialTarget = $0 }
                    )
                }
                .ignoresSafeArea()
            }
            .transition(.opacity)
            .zIndex(10)
        }
    }

    /// Brings the spotlighted element into view before the cut-out lands on it.
    private func scrollToTutorialTarget(_ target: TutorialTarget?, using proxy: ScrollViewProxy) {
        guard let target else { return }
        withAnimation(.easeInOut(duration: 0.35)) {
            proxy.scrollTo(target.rawValue, anchor: .center)
        }
    }

    @ViewBuilder
    private func content(metrics: AdaptiveScreenMetrics) -> some View {
        if metrics.usesWideLayout {
            wideContent(metrics: metrics)
        } else {
            compactContent
        }
    }

    private var compactContent: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            header
            StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
            if !store.isOnboardingCompleted {
                onboardingPrompt
            }
            mascotHero(height: 220)
            planWeekCard
            nextActionCard
            pendingSuggestionCard
            facts
        }
    }

    private func wideContent(metrics: AdaptiveScreenMetrics) -> some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            header
            StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)

            if !store.isOnboardingCompleted {
                onboardingPrompt
            }

            HStack(alignment: .top, spacing: metrics.columnSpacing) {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    mascotHero(height: 332)
                    planWeekCard
                    nextActionCard
                    pendingSuggestionCard
                }
                .frame(maxWidth: .infinity, alignment: .top)

                VStack(alignment: .leading, spacing: Spacing.lg) {
                    facts
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("TeoPateo")
                    .typeLabel()
                Text(greetingTitle)
                    .typeDisplay()
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            Button {
                isNotificationsPresented = true
            } label: {
                Image(systemName: store.notificationSettings.hasEnabledReminders ? "bell.fill" : "bell")
                    .font(.system(size: 23, weight: .regular, design: .rounded))
                    .foregroundColor(store.notificationSettings.hasEnabledReminders ? QuitTheme.cocoa : QuitTheme.faint)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Notifications")
            .accessibilityIdentifier("notifications-button")
        }
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Good night"
        }
    }

    private var greetingTitle: String {
        let name = store.displayName
        return name == "you" ? greeting : "\(greeting), \(name)"
    }

    // MARK: - Mascot hero (kept on the home screen, now reactive)

    private func mascotHero(height: CGFloat) -> some View {
        VStack(spacing: Spacing.smd) {
            MascotRoomView(onTap: encourage)
                .frame(height: height)
                .tutorialAnchor(.teo)
            Text(streakCaption)
                .font(.quitInput)
                .foregroundColor(QuitTheme.muted)
                .lineSpacing(3)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(isEncouragementVisible ? 0 : 1)
                .overlay {
                    Text(encouragement)
                        .typeBodySecondary()
                        .multilineTextAlignment(.center)
                        .opacity(isEncouragementVisible ? 1 : 0)
                }
                .animation(.easeOut(duration: 0.18), value: isEncouragementVisible)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(isEncouragementVisible ? encouragement : streakCaption)
                .accessibilityIdentifier("today-mascot-caption")
            rescueButton
        }
        .frame(maxWidth: .infinity)
    }

    private func encourage() {
        mascotTapCount += 1
        isEncouragementVisible = true
        UIAccessibility.post(notification: .announcement, argument: encouragement)
    }

    private var streakCaption: String {
        if !store.isOnboardingCompleted {
            return "Finish setup and Teo will build your plan."
        }
        let progress = store.progressSummary
        if progress.smokeFreeDays >= 1 {
            let unit = progress.smokeFreeDays == 1 ? "day" : "days"
            return "\(progress.smokeFreeDays) \(unit) smoke-free. Teo is proud of you."
        }
        if progress.cravingsHandled >= 1 {
            let unit = progress.cravingsHandled == 1 ? "craving" : "cravings"
            return "\(progress.cravingsHandled) \(unit) handled. Teo has your back."
        }
        return "Teo is right here with you."
    }

    // MARK: - Cards

    private var onboardingPrompt: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            HStack(alignment: .top, spacing: Spacing.smd) {
                Image(systemName: "list.clipboard")
                    .font(.system(size: IconSize.discGlyph, weight: .bold))
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: IconSize.disc, height: IconSize.disc)
                    .background(QuitTheme.peachSoft)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Finish your quit plan")
                        .typeSection()
                    Text("Set your triggers, reason, and first rescue actions.")
                        .typeBodySecondary()
                }
            }

            Button("Continue setup") {
                store.presentOnboarding()
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityIdentifier("continue-setup-button")
        }
        .quietCard()
    }

    @ViewBuilder
    private var nextActionCard: some View {
        let focus = store.todaysFocusPlan?.action.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let action = focus.isEmpty ? store.currentQuitPlan.nextBestAction.trimmingCharacters(in: .whitespacesAndNewlines) : focus
        if store.isOnboardingCompleted && !action.isEmpty {
            Button {
                Haptics.selection()
                store.selectedTab = .plan
            } label: {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Label("Your next step", systemImage: "arrow.turn.up.right")
                        .font(.quitSubheadBold)
                    Text(action)
                        .font(.quitTitle)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundColor(QuitTheme.ink)
                .padding(Spacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(QuitTheme.peachSoft, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            }
            .buttonStyle(PressFeedbackButtonStyle())
            .accessibilityLabel("Your next step. \(action)")
            .accessibilityHint("Opens your quit plan.")
            .accessibilityIdentifier("today-next-step-button")
            .tutorialAnchor(.nextAction)
        }
    }

    @ViewBuilder
    private var pendingSuggestionCard: some View {
        if let suggestion = store.highestPriorityPendingPlanSuggestion {
            if subscriptionStore.hasAccess(to: .adaptiveRecovery) {
                VStack(alignment: .leading, spacing: Spacing.smd) {
                    Text("Plan suggestion")
                        .typeSection()
                    Text(suggestion.title)
                        .font(.quitHeadline)
                        .foregroundColor(QuitTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(suggestion.evidenceSummary)
                        .typeBodySecondary()
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: Spacing.smd) {
                        Button("Accept") {
                            store.acceptPlanSuggestion(suggestion.id)
                        }
                        .buttonStyle(QuietButtonStyle())
                        Button("Review") {
                            store.selectedTab = .plan
                        }
                        .buttonStyle(QuietButtonStyle())
                    }
                }
                .quietCard()
            } else {
                VStack(alignment: .leading, spacing: Spacing.smd) {
                    Label("Adaptive plan support", systemImage: "lock.fill")
                        .typeSection()
                    Text("Premium turns your logged patterns into practical recovery adjustments while your basic quit plan stays yours.")
                        .typeBodySecondary()
                        .fixedSize(horizontal: false, vertical: true)
                    Button("See Premium support") {
                        subscriptionStore.presentPaywall(for: .adaptiveRecovery)
                    }
                    .buttonStyle(QuietButtonStyle())
                }
                .quietCard()
            }
        }
    }

    private var planWeekCard: some View {
        PlanWeekCard(days: store.currentWeekPlanAdherence)
            .tutorialAnchor(.calendar)
    }

    private var facts: some View {
        let insights = store.calculatedInsights

        return VStack(alignment: .leading, spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: Spacing.md) {
                HStack {
                    Text("Your progress")
                        .font(.quitSection)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    // The only tappable part of the section; the tiles below are display-only.
                    Button {
                        Haptics.selection()
                        store.selectedTab = .progress
                    } label: {
                        HStack(spacing: Spacing.xs) {
                            if !dynamicTypeSize.isAccessibilitySize {
                                Text("See more")
                            }
                            Image(systemName: "arrow.up.right")
                        }
                        .font(.quitSubheadBold)
                        .foregroundColor(QuitTheme.muted)
                        .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressFeedbackButtonStyle())
                    .accessibilityLabel("See more progress")
                    .accessibilityHint("Opens Progress.")
                    .accessibilityIdentifier("today-progress-button")
                }
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: Spacing.md) {
                            progressStatistics(insights)
                        }
                    } else {
                        HStack(alignment: .top, spacing: Spacing.smd) {
                            progressStatistics(insights)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Your progress")
                .accessibilityValue("\(insights.smokeFreeSummary) smoke-free. \(insights.cravingsHandled) cravings handled. \(insights.moneySavedSummary) saved.")
                .accessibilityIdentifier("today-progress-summary")
            }
            .foregroundColor(QuitTheme.ink)

            Button {
                Haptics.selection()
                store.selectedTab = .progress
            } label: {
                HStack(alignment: .center, spacing: Spacing.smd) {
                    Image(systemName: "clock")
                        .font(.quitHeadline)
                        .frame(width: 44, height: 44)
                        .background(QuitTheme.paper, in: Circle())
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(insights.riskWindows.isEmpty ? "Getting to know you" : "A time to prepare for")
                            .font(.quitSubheadBold)
                            .foregroundColor(QuitTheme.muted)
                        Text(insights.riskWindows.first?.title ?? "Your patterns start with a craving log.")
                            .font(insights.riskWindows.isEmpty ? .quitInput : .quitHeadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.quitCaption)
                        .foregroundColor(QuitTheme.muted)
                }
                .foregroundColor(QuitTheme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Spacing.sm)
                .contentShape(Rectangle())
            }
            .buttonStyle(QuietRowButtonStyle())
            .accessibilityHint("Opens your craving patterns in Progress.")
            .accessibilityIdentifier("today-patterns-button")
        }
        .padding(.top, Spacing.sm)
    }

    private func progressStatistics(_ insights: CalculatedInsights) -> some View {
        Group {
            progressStatistic("Smoke-free", value: insights.smokeFreeSummary, symbol: "leaf", color: QuitTheme.sage.opacity(0.28))
            progressStatistic("Cravings handled", value: "\(insights.cravingsHandled)", symbol: "wind", color: QuitTheme.peachSoft)
            progressStatistic("Saved", value: insights.moneySavedSummary, symbol: "banknote", color: QuitTheme.paper)
        }
    }

    @ViewBuilder
    private func progressStatistic(_ title: String, value: String, symbol: String, color: Color) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            HStack(spacing: Spacing.md) {
                Image(systemName: symbol)
                    .font(.quitHeadline)
                    .frame(width: 44, height: 44)
                    .background(color, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(value).font(.quitTitle).monospacedDigit()
                    Text(title).font(.quitBody).foregroundColor(QuitTheme.muted)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            VStack(spacing: Spacing.smd) {
                VStack(spacing: Spacing.sm) {
                    Image(systemName: symbol)
                        .font(.quitSection)
                        .foregroundColor(QuitTheme.muted)
                    Text(value)
                        .font(.quitTitle)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(.horizontal, Spacing.xs)
                .frame(maxWidth: .infinity)
                .frame(height: 104)
                .background(color, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                Text(title)
                    .font(.quitSubhead)
                    .foregroundColor(QuitTheme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Rescue (under Teo; the only rescue entry on this screen)

    // The emergency action: the only solid warm-red element in the app, so it is never mistaken for an ordinary button.
    private var rescueButton: some View {
        Button {
            Haptics.impact(.medium)
            if subscriptionStore.hasAccess(to: .fullRescue) {
                store.isCravingModePresented = true
            } else {
                store.isFreeRescueFallbackPresented = true
            }
        } label: {
            Text("I want to smoke")
                .font(.quitHeadline)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.xl)
                .frame(minHeight: 56)
                .background(QuitTheme.danger, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .accessibilityLabel("Start craving rescue")
        .accessibilityHint(rescueAccessibilityHint)
        .accessibilityIdentifier("start-rescue-button")
        .tutorialAnchor(.rescue)
    }

    private var rescueAccessibilityHint: String {
        subscriptionStore.hasAccess(to: .fullRescue)
            ? "Opens the 10-minute craving mode."
            : "Opens free breathing, delay, and quitline support."
    }
}

private struct PlanWeekCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .headline) private var dayDiameter: CGFloat = 40

    let days: [DailyPlanAdherenceDay]

    private var titleDate: Date? {
        days.first(where: \.isToday)?.date ?? days.first?.date
    }

    var body: some View {
        VStack(spacing: Spacing.md) {
            HStack {
                Spacer()
                Text(titleDate?.formatted(.dateTime.month(.wide).year()) ?? "")
                    .font(.quitSection)
                    .foregroundColor(QuitTheme.ink)
                    .accessibilityIdentifier("plan-week-card")
                Spacer()
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: dynamicTypeSize.isAccessibilitySize ? 2 : 7), spacing: Spacing.md) {
                ForEach(days) { day in
                    VStack(spacing: Spacing.smd) {
                        Text(weekdayLetter(for: day.date))
                            .font(.quitSubheadBold)
                            .foregroundColor(QuitTheme.faint)

                            Text(day.date.formatted(.dateTime.day()))
                                .font(.quitHeadline)
                                .foregroundColor(dayTextColor(for: day.status))
                                .minimumScaleFactor(0.75)
                                .frame(width: dayDiameter, height: dayDiameter)
                                .background(dayColor(for: day.status))
                                .clipShape(Circle())
                            .overlay {
                                Circle()
                                    .stroke(day.isToday ? QuitTheme.cocoa.opacity(0.34) : Color.clear, lineWidth: 2)
                            }
                            .accessibilityLabel(accessibilityLabel(for: day))
                            .accessibilityIdentifier("plan-week-day-\(statusIdentifier(for: day.status))")
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(QuitSurface())
    }

    private func weekdayLetter(for date: Date) -> String {
        String(date.formatted(.dateTime.weekday(.abbreviated)).prefix(1))
    }

    private func dayColor(for status: DailyPlanAdherenceStatus?) -> Color {
        switch status {
        case .achieved:
            return QuitTheme.sage
        case .slightMiss:
            return QuitTheme.peach
        case .missed:
            return QuitTheme.danger.opacity(0.16) // still warm red, but no longer the loudest thing on Today
        case nil:
            return QuitTheme.background.opacity(0.72)
        }
    }

    private func dayTextColor(for status: DailyPlanAdherenceStatus?) -> Color {
        switch status {
        case .achieved:
            return QuitTheme.onSage
        case .missed:
            return QuitTheme.danger
        case .slightMiss:
            return QuitTheme.cocoa
        case nil:
            return QuitTheme.faint
        }
    }

    private func statusIdentifier(for status: DailyPlanAdherenceStatus?) -> String {
        switch status {
        case .achieved:
            return "achieved"
        case .slightMiss:
            return "slight-miss"
        case .missed:
            return "missed"
        case nil:
            return "not-logged"
        }
    }

    private func accessibilityLabel(for day: DailyPlanAdherenceDay) -> String {
        let date = day.date.formatted(.dateTime.weekday(.wide).month(.wide).day())
        let status: String
        switch day.status {
        case .achieved:
            status = "plan achieved"
        case .slightMiss:
            status = "slightly missed plan"
        case .missed:
            status = "missed plan"
        case nil:
            status = "not logged"
        }

        return "\(date), \(status)"
    }
}

private struct MascotRoomView: View {
    let onTap: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var curtainsClosed = false
    @State private var paintingSwings: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let cornerX = width * 0.5
            let floorY = height * 0.66

            let wall = WallProjection(cornerX: cornerX, floorY: floorY, eyeY: height * 0.32, floorDrop: 52 / (cornerX - 8))
            let line = StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round)

            ZStack {
                // A window on the left wall and a small painting on the right, kept clear of Teo.
                windowArt(wall, c: cornerX, h: height)
                paintingArt(wall, c: cornerX, h: height)

                roomLines(width: width, cornerX: cornerX, floorY: floorY)
                    .stroke(QuitTheme.ink.opacity(0.18), style: line)

                TeoGroundShadow(size: 134, flatness: 0.11)
                    .position(x: cornerX, y: floorY + 24)  // the rig's paws sit higher in its frame than the onboarding clip's

                AnimatedMascotView(size: 164, onTap: onTap)
                    .position(x: cornerX, y: floorY - 27)
            }
            .frame(width: width, height: height)
        }
    }

    /// The window's view follows the time of day: sun, dusk, or moon and stars.
    @ViewBuilder
    private func windowArt(_ wall: WallProjection, c: CGFloat, h: CGFloat) -> some View {
        let d0 = c * 0.5, d1 = c * 0.84, y0 = h * 0.17, y1 = h * 0.46
        let dm = (d0 + d1) / 2, span = y1 - y0
        let p = { (d: CGFloat, y: CGFloat) in wall.point(side: -1, d: d, y: y) }
        let hour = Calendar.current.component(.hour, from: Date())
        let phase = (6..<17).contains(hour) ? 0 : (17..<21).contains(hour) ? 1 : 2
        // Only the app palette: peach and terracotta skies, a warm brown night rather than navy.
        let cream = Color(red: 1, green: 0.96, blue: 0.88)
        let sky: [Color] = [
            [RoomArt.paper, RoomArt.peach],
            [RoomArt.peach, RoomArt.terracotta.opacity(0.45)],
            [Color(red: 0.33, green: 0.25, blue: 0.2), Color(red: 0.5, green: 0.39, blue: 0.31)]
        ][phase]
        let rodY = y0 - h * 0.035

        ZStack {
            Rectangle().fill(LinearGradient(colors: sky, startPoint: UnitPoint(x: 0.5, y: y0 / h), endPoint: UnitPoint(x: 0.5, y: y1 / h)))
            if phase == 2 {
                ForEach([(0.6, 0.2), (0.86, 0.34), (0.72, 0.5), (0.95, 0.14)], id: \.0) { star in
                    Circle().fill(cream).frame(width: 2, height: 2)
                        .position(p(d0 + (d1 - d0) * star.0, y0 + span * star.1))
                }
            }
            Circle()
                .fill(phase == 2 ? cream : RoomArt.terracotta.opacity(phase == 1 ? 0.75 : 0.55))
                .frame(width: 11, height: 11)
                .position(p(d0 + (d1 - d0) * 0.3, y0 + span * (phase == 1 ? 0.55 : 0.3)))
            Path { path in
                path.move(to: p(d0, y1))
                path.addLine(to: p(d0, y0 + span * 0.66))
                path.addQuadCurve(to: p(d1, y0 + span * 0.76), control: p(dm, y0 + span * 0.5))
                path.addLine(to: p(d1, y1))
                path.closeSubpath()
            }
            .fill(RoomArt.sage.opacity(phase == 2 ? 0.55 : 0.9))
        }
        .clipShape(wall.quad(side: -1, d0: d0, d1: d1, y0: y0, y1: y1))
        wall.window(d0: d0, d1: d1, y0: y0, y1: y1)
            .stroke(QuitTheme.ink.opacity(0.24), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        // a small plant on the sill
        // a solid ledge: a little wider than the window, with a slim front face under its top
        wall.quad(side: -1, d0: d0 - 7, d1: d1 + 7, y0: y1 + 1, y1: y1 + 7)
            .fill(QuitTheme.muted.opacity(0.5))
        wall.quad(side: -1, d0: d0 - 7, d1: d1 + 7, y0: y1 + 1, y1: y1 + 3.5)
            .fill(QuitTheme.paper.opacity(0.6))
        wall.quad(side: -1, d0: d0 - 7, d1: d1 + 7, y0: y1 + 1, y1: y1 + 7)
            .stroke(QuitTheme.ink.opacity(0.28), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
        let sill = p(d0 + (d1 - d0) * 0.62, y1 + 2.5)
        ZStack(alignment: .bottom) {
            ForEach([-30.0, 0, 30], id: \.self) { angle in
                Capsule().fill(QuitTheme.sage).frame(width: 5, height: 13)
                    .rotationEffect(.degrees(angle), anchor: .bottom)
                    .offset(y: -7)
            }
            Path { path in
                path.addLines([CGPoint(x: 0, y: 0), CGPoint(x: 12, y: 0), CGPoint(x: 10, y: 10), CGPoint(x: 2, y: 10)])
                path.closeSubpath()
            }
            .fill(QuitTheme.danger.opacity(0.6))
            .frame(width: 12, height: 10)
        }
        .frame(width: 24, height: 30, alignment: .bottom)
        .position(x: sill.x, y: sill.y - 15)
        // tied-back curtains on a rod
        Path { path in
            path.move(to: p(d0 - c * 0.1, rodY))
            path.addLine(to: p(d1 + c * 0.1, rodY))
        }
        .stroke(QuitTheme.muted.opacity(0.7), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        ForEach([(d0 - c * 0.07, d0 + c * 0.035), (d1 + c * 0.07, d1 - c * 0.035)], id: \.0) { panel in
            CurtainShape(wall: wall, outer: panel.0, inner: panel.1, meet: dm, top: rodY, tie: y1 - span * 0.25,
                         bottom: y1 + h * 0.07, closed: curtainsClosed ? 1 : 0)
                .fill(QuitTheme.peach)
                .overlay(
                    CurtainShape(wall: wall, outer: panel.0, inner: panel.1, meet: dm, top: rodY, tie: y1 - span * 0.25,
                                 bottom: y1 + h * 0.07, closed: curtainsClosed ? 1 : 0)
                        .stroke(QuitTheme.ink.opacity(0.14), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
                )
        }
        // tapping the window draws or opens the curtains
        let hit = [p(d0 - c * 0.1, rodY), p(d1 + c * 0.1, rodY), p(d0 - c * 0.1, y1 + h * 0.07), p(d1 + c * 0.1, y1 + h * 0.07)]
        let xs = hit.map(\.x), ys = hit.map(\.y)
        Button {
            Haptics.selection()
            withAnimation(reduceMotion ? nil : .spring(response: 0.7, dampingFraction: 0.85)) { curtainsClosed.toggle() }
        } label: {
            Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(width: (xs.max() ?? 0) - (xs.min() ?? 0), height: (ys.max() ?? 0) - (ys.min() ?? 0))
        .position(x: ((xs.max() ?? 0) + (xs.min() ?? 0)) / 2, y: ((ys.max() ?? 0) + (ys.min() ?? 0)) / 2)
        .accessibilityLabel("Window")
        .accessibilityValue(curtainsClosed ? "Curtains closed" : "Curtains open")
        .accessibilityHint(curtainsClosed ? "Opens the curtains" : "Closes the curtains")
        .accessibilityIdentifier("today-room-window")
    }

    /// A small landscape in a wooden frame, hung from a nail.
    @ViewBuilder
    private func paintingArt(_ wall: WallProjection, c: CGFloat, h: CGFloat) -> some View {
        let d0 = c * 0.56, d1 = c * 0.8, y0 = h * 0.2, y1 = h * 0.36
        let a0 = d0 + c * 0.025, a1 = d1 - c * 0.025, ay0 = y0 + h * 0.016, ay1 = y1 - h * 0.016
        let am = (a0 + a1) / 2, span = ay1 - ay0
        let p = { (d: CGFloat, y: CGFloat) in wall.point(side: 1, d: d, y: y) }
        let nail = p((d0 + d1) / 2, y0 - h * 0.06)

        ZStack {
        Path { path in
            path.move(to: p(d0 + c * 0.04, y0))
            path.addLine(to: p((d0 + d1) / 2, y0 - h * 0.06))
            path.addLine(to: p(d1 - c * 0.04, y0))
        }
        .stroke(QuitTheme.ink.opacity(0.22), lineWidth: 1)
        wall.quad(side: 1, d0: d0, d1: d1, y0: y0, y1: y1).fill(QuitTheme.muted.opacity(0.55))
        wall.quad(side: 1, d0: a0, d1: a1, y0: ay0, y1: ay1).fill(RoomArt.paper)
        Circle().fill(RoomArt.terracotta.opacity(0.6)).frame(width: 9, height: 9)
            .position(p(a0 + (a1 - a0) * 0.68, ay0 + span * 0.32))
        Path { path in
            path.move(to: p(a0, ay1))
            path.addLine(to: p(a0, ay0 + span * 0.55))
            path.addQuadCurve(to: p(a1, ay0 + span * 0.7), control: p(am, ay0 + span * 0.3))
            path.addLine(to: p(a1, ay1))
            path.closeSubpath()
        }
        .fill(RoomArt.peach)
        Path { path in
            path.move(to: p(a0, ay1))
            path.addLine(to: p(a0, ay0 + span * 0.82))
            path.addQuadCurve(to: p(a1, ay0 + span * 0.72), control: p(am + c * 0.03, ay0 + span * 0.95))
            path.addLine(to: p(a1, ay1))
            path.closeSubpath()
        }
        .fill(RoomArt.sage)
        }
        .modifier(SwingEffect(swings: paintingSwings, pivot: nail))
        Circle().fill(QuitTheme.ink.opacity(0.3)).frame(width: 3, height: 3)
            .position(nail)
        // tapping the painting sets it swinging on its nail
        let corners = [nail, p(d0, y1), p(d1, y1), p(d0, y0), p(d1, y0)]
        let xs = corners.map(\.x), ys = corners.map(\.y)
        Button {
            Haptics.selection()
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 1.8)) { paintingSwings = paintingSwings.rounded(.down) + 1 }
        } label: {
            Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(width: (xs.max() ?? 0) - (xs.min() ?? 0) + 16, height: (ys.max() ?? 0) - (ys.min() ?? 0) + 8)
        .position(x: ((xs.max() ?? 0) + (xs.min() ?? 0)) / 2, y: ((ys.max() ?? 0) + (ys.min() ?? 0)) / 2)
        .accessibilityLabel("Painting")
        .accessibilityHint("Gives the painting a little swing")
        .accessibilityIdentifier("today-room-painting")
    }

    private func roomLines(width: CGFloat, cornerX: CGFloat, floorY: CGFloat) -> Path {
        Path { path in
            path.move(to: CGPoint(x: cornerX, y: 16))
            path.addLine(to: CGPoint(x: cornerX, y: floorY))

            path.move(to: CGPoint(x: cornerX, y: floorY))
            path.addLine(to: CGPoint(x: 8, y: floorY + 52))

            path.move(to: CGPoint(x: cornerX, y: floorY))
            path.addLine(to: CGPoint(x: width - 8, y: floorY + 52))
        }
    }
}

/// One left-wall curtain panel. Open (`closed` 0) it's gathered at the tie; closed (1) it hangs straight to `meet`.
private struct CurtainShape: Shape {
    let wall: WallProjection
    let outer: CGFloat
    let inner: CGFloat
    let meet: CGFloat
    let top: CGFloat
    let tie: CGFloat
    let bottom: CGFloat
    var closed: CGFloat

    var animatableData: CGFloat {
        get { closed }
        set { closed = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let p = { (d: CGFloat, y: CGFloat) in wall.point(side: -1, d: d, y: y) }
        let edge = inner + (meet - inner) * closed
        let gathered = outer + (edge - outer) * (0.45 + 0.55 * closed)
        let hem = outer + (edge - outer) * (0.75 + 0.25 * closed)
        return Path { path in
            path.move(to: p(outer, top))
            path.addLine(to: p(edge, top))
            path.addQuadCurve(to: p(gathered, tie), control: p(edge, top + (tie - top) * 0.7))
            path.addQuadCurve(to: p(hem, bottom), control: p(gathered, tie + (bottom - tie) * 0.4))
            path.addLine(to: p(outer, bottom))
            path.closeSubpath()
        }
    }
}

/// A damped swing around `pivot`. Each whole step of `swings` is one swing: the angle starts and ends at zero,
/// so animating to the next integer plays it once.
private struct SwingEffect: GeometryEffect {
    var swings: CGFloat
    let pivot: CGPoint

    var animatableData: CGFloat {
        get { swings }
        set { swings = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let f = swings - swings.rounded(.down)
        let angle = 0.13 * sin(f * .pi * 5) * pow(1 - f, 2)
        let t = CGAffineTransform(translationX: pivot.x, y: pivot.y)
            .rotated(by: angle)
            .translatedBy(x: -pivot.x, y: -pivot.y)
        return ProjectionTransform(t)
    }
}

/// Light-palette colours for what's seen through the window and inside the painting, so dark mode
/// doesn't turn them into night; only the clock does.
private enum RoomArt {
    static let paper = Color(red: 1, green: 0.996, blue: 0.976)
    static let peach = Color(red: 0.973, green: 0.843, blue: 0.667)
    static let sage = Color(red: 0.698, green: 0.769, blue: 0.643)
    static let terracotta = Color(red: 0.69, green: 0.259, blue: 0.184)
}

/// Maps a point on a wall to the screen: `d` is the distance from the corner line, `y` the height at the corner.
/// Horizontal wall lines fan out from the corner, flat at eye height, matching the floor lines' slope at `floorY`.
private struct WallProjection {
    let cornerX: CGFloat
    let floorY: CGFloat
    let eyeY: CGFloat
    let floorDrop: CGFloat

    func point(side: CGFloat, d: CGFloat, y: CGFloat) -> CGPoint {
        CGPoint(x: cornerX + side * d, y: y + (y - eyeY) / (floorY - eyeY) * floorDrop * d)
    }

    func quad(side: CGFloat, d0: CGFloat, d1: CGFloat, y0: CGFloat, y1: CGFloat) -> Path {
        Path { p in
            p.addLines([point(side: side, d: d0, y: y0), point(side: side, d: d1, y: y0),
                        point(side: side, d: d1, y: y1), point(side: side, d: d0, y: y1)])
            p.closeSubpath()
        }
    }

    /// Left-wall window: frame and a cross of mullions.
    func window(d0: CGFloat, d1: CGFloat, y0: CGFloat, y1: CGFloat) -> Path {
        var p = quad(side: -1, d0: d0, d1: d1, y0: y0, y1: y1)
        let dm = (d0 + d1) / 2, ym = (y0 + y1) / 2
        p.move(to: point(side: -1, d: dm, y: y0)); p.addLine(to: point(side: -1, d: dm, y: y1))
        p.move(to: point(side: -1, d: d0, y: ym)); p.addLine(to: point(side: -1, d: d1, y: ym))
        return p
    }
}

// MARK: - First-run tutorial (one-time coach marks)

/// Elements on Today that the tutorial can spotlight.
private enum TutorialTarget: String {
    case teo, calendar, nextAction, rescue
}

private struct TutorialAnchorKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private extension View {
    /// Reports this view's frame so the tutorial overlay can spotlight it, and
    /// tags it with a scroll id so the tour can bring it into view.
    func tutorialAnchor(_ target: TutorialTarget) -> some View {
        self
            .id(target.rawValue)
            .anchorPreference(key: TutorialAnchorKey.self, value: .bounds) { anchor in
                [target.rawValue: anchor]
            }
    }
}

/// A small downward triangle used as the tab-bar tip's tail.
private struct DownCaret: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct TutorialTip {
    /// `nil` means there's no Today element to spotlight (e.g. a tab-bar tip).
    let target: TutorialTarget?
    let title: String
    let text: String
    /// Anchors the card to the bottom with a caret aimed at the tab bar.
    var pointsAtTabBar = false
}

/// A dimmed overlay that spotlights one Today element at a time with a short
/// instruction and a "Got it!" button. Warm, minimalist, and dismissible.
private struct TutorialCoachMarks: View {
    let rects: [String: CGRect]
    let size: CGSize
    let safeInsets: EdgeInsets
    let onDone: () -> Void
    let onActiveTargetChange: (TutorialTarget?) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0

    private static let allTips: [TutorialTip] = [
        TutorialTip(
            target: .teo,
            title: "Meet Teo",
            text: "Your companion through this. Tap Teo any time for a little lift."
        ),
        TutorialTip(
            target: .calendar,
            title: "Your week at a glance",
            text: "Each day fills in as you check in, so your streak is easy to see."
        ),
        TutorialTip(
            target: .nextAction,
            title: "Start here",
            text: "One small step for today. Tap it to open your plan."
        ),
        TutorialTip(
            target: .rescue,
            title: "When a craving hits",
            text: "Tap “I want to smoke” for a 10-minute rescue. Teo stays with you until it passes."
        ),
        TutorialTip(
            target: nil,
            title: "Check in daily",
            text: "Tap Check-in to tell Teo how your day went. Plan, Progress, and Coach are here too.",
            pointsAtTabBar: true
        )
    ]

    /// Only show tips whose target is actually on screen (plus the centered one).
    private var tips: [TutorialTip] {
        Self.allTips.filter { tip in
            guard let target = tip.target else { return true }
            return rects[target.rawValue] != nil
        }
    }

    var body: some View {
        let safeIndex = min(index, max(tips.count - 1, 0))
        let tip = tips[safeIndex]
        let hole = tip.target.flatMap { rects[$0.rawValue] }

        ZStack {
            spotlight(hole: hole)
                .frame(width: size.width, height: size.height)
                .contentShape(Rectangle())
                .onTapGesture { }

            cardLayer(tip: tip, hole: hole, index: safeIndex)
        }
        .accessibilityAddTraits(.isModal)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: index)
        .onAppear { onActiveTargetChange(tip.target) }
        .onChange(of: index) { newIndex in
            let safe = min(newIndex, max(tips.count - 1, 0))
            onActiveTargetChange(tips[safe].target)
        }
    }

    private func spotlight(hole: CGRect?) -> some View {
        Path { path in
            path.addRect(CGRect(origin: .zero, size: size))
            if let hole {
                let padded = hole.insetBy(dx: -10, dy: -10)
                path.addRoundedRect(in: padded, cornerSize: CGSize(width: 18, height: 18))
            }
        }
        .fill(Color.black.opacity(0.58), style: FillStyle(eoFill: true))
    }

    @ViewBuilder
    private func cardLayer(tip: TutorialTip, hole: CGRect?, index: Int) -> some View {
        // Keep the card clear of the highlight: top-half targets (and the tab-bar
        // tip) push the card to the bottom, lower targets push it to the top.
        let placeAtBottom = tip.pointsAtTabBar
            || (hole?.midY ?? size.height / 2) < size.height / 2

        VStack(spacing: 0) {
            if placeAtBottom {
                Spacer(minLength: 0)
                cardWithCaret(tip: tip, index: index)
            } else {
                cardWithCaret(tip: tip, index: index)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, safeInsets.top + Spacing.md)
        .padding(.bottom, safeInsets.bottom + (tip.pointsAtTabBar ? Spacing.xs : Spacing.md))
        .frame(width: size.width, height: size.height)
    }

    /// The card, plus a downward tail aimed at the centered Check-in tab for
    /// tab-bar tips. The tail sits flush against the card so it reads as one piece.
    private func cardWithCaret(tip: TutorialTip, index: Int) -> some View {
        VStack(spacing: 0) {
            card(tip: tip, index: index)
            if tip.pointsAtTabBar {
                DownCaret()
                    .fill(QuitTheme.paper)
                    .frame(width: 28, height: 13)
                    .padding(.top, -1)
                    .accessibilityHidden(true)
            }
        }
    }

    private func card(tip: TutorialTip, index: Int) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text(verbatim: String(format: L10n.string("%d of %d"), index + 1, tips.count))
                .typeLabel()
            Text(L10n.key(tip.title))
                .typeSection()
            Text(L10n.key(tip.text))
                .typeBodySecondary()
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button(action: onDone) {
                    Text(L10n.key("Skip"))
                        .font(.quitSubheadBold)
                        .foregroundColor(QuitTheme.muted)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityIdentifier("tutorial-skip")

                Spacer(minLength: Spacing.lg)

                Button(action: advance) {
                    Text(L10n.key("Got it!"))
                }
                .buttonStyle(PrimaryActionButtonStyle())
                .accessibilityIdentifier("tutorial-got-it")
            }
            .padding(.top, Spacing.xs)
        }
        .quietCard()
        .frame(maxWidth: 360)
        .shadow(color: Color.black.opacity(0.18), radius: 18, x: 0, y: 8)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }

    private func advance() {
        Haptics.selection()
        if index >= tips.count - 1 {
            onDone()
        } else {
            index += 1
        }
    }
}
