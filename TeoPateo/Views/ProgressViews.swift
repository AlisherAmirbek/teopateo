import SwiftUI

// MARK: - Formatting

enum ProgressFormat {
    private static let currency: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    static func money(_ amount: Double) -> String {
        currency.string(from: NSNumber(value: amount.rounded())) ?? "$\(Int(amount.rounded()))"
    }

    static func day(_ date: Date) -> String { date.formatted(.dateTime.month(.abbreviated).day()) }
    static func weekdayDay(_ date: Date) -> String { date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) }
    static func days(_ count: Int) -> String { count == 1 ? "1 day" : "\(count) days" }
    static func cravings(_ count: Int) -> String { count == 1 ? "1 craving" : "\(count) cravings" }
    static func hours(_ hours: Double) -> String { "\(Int(hours.rounded())) h" }

    static func dayAndTime(_ date: Date, calendar: Calendar = .current) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        if calendar.isDateInToday(date) { return "today, \(time)" }
        if calendar.isDateInYesterday(date) { return "yesterday, \(time)" }
        return "\(day(date)), \(time)"
    }

    /// "30 smoke-free days", "50 cravings handled", "$250 saved".
    static func goalTitle(_ definition: MilestoneDefinition) -> String {
        let count = Int(definition.threshold)
        switch definition.category {
        case .smokeFreeDays: return count >= 365 ? "A year smoke-free" : count == 1 ? "1 smoke-free day" : "\(count) smoke-free days"
        case .cravings: return count == 1 ? "1 craving handled" : "\(count) cravings handled"
        case .money: return "\(money(definition.threshold)) saved"
        case .practice, .triggers: return definition.label
        }
    }

    static func remaining(_ status: MilestoneStatus) -> String {
        let left = status.remaining.rounded(.up)
        switch status.definition.category {
        case .smokeFreeDays: return "\(days(Int(left))) to go"
        case .money: return "\(money(max(1, status.remaining.rounded()))) to go"
        default: return "\(Int(left)) to go"
        }
    }

    /// "in 8 days", "in 23 cravings", "in $72".
    static func until(_ status: MilestoneStatus) -> String {
        let left = status.remaining.rounded(.up)
        switch status.definition.category {
        case .smokeFreeDays: return "in \(days(Int(left)))"
        case .cravings: return "in \(cravings(Int(left)))"
        case .money: return "in \(money(left))"
        case .practice, .triggers: return "\(Int(left)) to go"
        }
    }
}

extension MilestoneCategory {
    var symbol: String {
        switch self {
        case .smokeFreeDays: return "sun.max"
        case .cravings: return "wind"
        case .money: return "dollarsign.circle"
        case .practice: return "checkmark.seal"
        case .triggers: return "scope"
        }
    }

    var shortTitle: String {
        switch self {
        case .smokeFreeDays: return "Days"
        case .cravings: return "Cravings"
        case .money: return "Money"
        case .practice: return "Practice"
        case .triggers: return "Triggers"
        }
    }

    var tint: Color {
        switch self {
        case .smokeFreeDays: return QuitTheme.sage.opacity(0.32)
        case .cravings: return QuitTheme.peach
        case .money: return QuitTheme.paper
        case .practice, .triggers: return Color.clear
        }
    }
}

// MARK: - Small shared pieces

struct ProgressChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.quitCaption)
            .foregroundColor(QuitTheme.ink)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, 3)
            .background(QuitTheme.peach, in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
    }
}

struct ProgressBar: View {
    let fraction: Double
    var height: CGFloat = 10
    var fill = QuitTheme.sage
    var track = QuitTheme.sage.opacity(0.32)

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(fill).frame(width: proxy.size.width * CGFloat(min(1, max(0, fraction))))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Teo in the badge's costume. Badges share one crop, so Teo is the same size in each.
struct BadgeArt: View {
    let definition: MilestoneDefinition
    var silhouette = false

    var body: some View {
        let showsArt = !silhouette && definition.badgeName != nil
        Image(definition.badgeAsset)
            .renderingMode(showsArt ? .original : .template)
            .resizable()
            .aspectRatio(720.0 / 620.0, contentMode: .fit)
            .foregroundColor(QuitTheme.ink.opacity(0.1))
            .accessibilityHidden(true)
    }
}

private struct CategoryHeader: View {
    let category: MilestoneCategory
    let count: String
    var big: String?

    private var iconFill: Color {
        switch category {
        case .smokeFreeDays: return QuitTheme.sage
        case .cravings: return QuitTheme.paper.opacity(0.7)
        case .money: return QuitTheme.peach
        case .practice, .triggers: return .clear
        }
    }

    var body: some View {
        HStack(spacing: Spacing.smd) {
            Image(systemName: category.symbol)
                .font(.quitHeadline)
                .foregroundColor(QuitTheme.cocoa)
                .frame(width: 44, height: 44)
                .background(iconFill, in: Circle())
                .overlay(Circle().strokeBorder(QuitTheme.line, lineWidth: category == .practice || category == .triggers ? 1.5 : 0))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(category.title).font(.quitHeadline).foregroundColor(QuitTheme.ink)
                if let big {
                    Text(big).font(.quitTitle).foregroundColor(QuitTheme.ink).monospacedDigit()
                }
            }
            Spacer(minLength: Spacing.sm)
            Text(count)
                .font(.quitCaption)
                .foregroundColor(QuitTheme.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, Spacing.xs)
                .background(QuitTheme.ink.opacity(0.07), in: Capsule())
        }
        .accessibilityElement(children: .combine)
    }
}

/// Stops along one line, evenly spaced. `filled` is in stop units: 0 is the first stop, count - 1 the last.
private struct StopTrack: View {
    struct Stop: Identifiable {
        enum Mark { case done, current, next, locked }
        let id: String
        let title: String
        let detail: String?
        let mark: Mark
    }

    let stops: [Stop]
    let filled: Double
    var onTap: ((String) -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(stops) { stop in
                Button {
                    onTap?(stop.id)
                } label: {
                    VStack(spacing: 6) {
                        mark(stop.mark)
                        Text(stop.title)
                            .font(.quitCaption)
                            .foregroundColor(stop.mark == .locked ? QuitTheme.muted : QuitTheme.ink)
                        if let detail = stop.detail {
                            Text(detail).font(.quitCaptionRegular).foregroundColor(QuitTheme.muted)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressFeedbackButtonStyle())
                .disabled(onTap == nil || stop.mark == .next || stop.mark == .locked)
                .accessibilityLabel([stop.title, stop.detail].compactMap { $0 }.joined(separator: ", "))
                .accessibilityValue(stop.mark == .done || stop.mark == .current ? "Earned" : "Not yet")
            }
        }
        .background(alignment: .topLeading) {
            GeometryReader { proxy in
                let column = proxy.size.width / CGFloat(max(stops.count, 1))
                Capsule()
                    .fill(QuitTheme.ink.opacity(0.14))
                    .frame(width: column * CGFloat(stops.count - 1), height: 6)
                    .offset(x: column / 2, y: 11)
                Capsule()
                    .fill(QuitTheme.cocoa)
                    .frame(width: column * CGFloat(max(0, filled)), height: 6)
                    .offset(x: column / 2, y: 11)
            }
        }
    }

    @ViewBuilder
    private func mark(_ mark: Stop.Mark) -> some View {
        switch mark {
        case .done, .current:
            Circle()
                .fill(mark == .current ? QuitTheme.sage : QuitTheme.cocoa)
                .frame(width: 28, height: 28)
                .overlay(
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(mark == .current ? QuitTheme.onSage : QuitTheme.onCocoa)
                )
        case .next:
            Circle().fill(QuitTheme.paper).frame(width: 28, height: 28)
                .overlay(Circle().strokeBorder(QuitTheme.cocoa, lineWidth: 2))
        case .locked:
            Circle().fill(QuitTheme.paper).frame(width: 28, height: 28)
                .overlay(Circle().strokeBorder(QuitTheme.ink.opacity(0.2), lineWidth: 2))
        }
    }
}

private func statuses(in category: MilestoneCategory, _ all: [MilestoneStatus]) -> [MilestoneStatus] {
    all.filter { $0.definition.category == category }
}

// MARK: - Run hero

struct RunHeroView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let input: ProgressInput

    private var state: RunHeroState { ProgressEngine.runHeroState(input) }
    private var freeDays: [Date] { ProgressEngine.smokeFreeDays(input) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(eyebrow).font(.quitLabel).foregroundColor(QuitTheme.muted)
            HStack(alignment: .bottom, spacing: Spacing.smd) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                        Text(headline).typeDisplay().fixedSize(horizontal: false, vertical: true)
                        if isNewBest { ProgressChip(text: "New best") }
                    }
                    if let subline {
                        Text(subline).typeSection().fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.bottom, Spacing.sm)
                Spacer(minLength: 0)
                if !dynamicTypeSize.isAccessibilitySize {
                    ZStack(alignment: .bottom) {
                        Ellipse().fill(QuitTheme.ink.opacity(0.1)).frame(width: 88, height: 12)
                        Image(teoAsset).resizable().scaledToFit().frame(width: 100).padding(.bottom, 5)
                    }
                    .frame(width: 112, height: 124, alignment: .bottom)
                    .accessibilityHidden(true)
                }
            }
            .padding(.top, Spacing.xs)
            track
            Text(caption)
                .font(.quitSubhead)
                .foregroundColor(QuitTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.smd)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var isNewBest: Bool {
        if case let .running(days, best, _) = state { return best > 0 && days > best }
        return false
    }

    private var eyebrow: String {
        if case .onPlan = state { return "On-plan run" }
        return "Smoke-free run"
    }

    private var headline: String {
        switch state {
        case .notStarted: return "Day 1 starts tonight."
        case let .running(days, _, _): return "Day \(days)"
        case .restartingToday: return "A new run starts today."
        case .restartsTomorrow: return "A new run starts tomorrow."
        case let .onPlan(days, _, _): return days == 0 ? "Day 1 starts tonight." : "Day \(days)"
        }
    }

    private var subline: String? {
        switch state {
        case let .running(days, best, _):
            if best == 0 { return days == 1 ? "Your first run has begun." : "Your first run." }
            return days > best ? "Longer than ever before." : "Your best is \(ProgressFormat.days(best))."
        case let .onPlan(days, _, _):
            guard days > 0 else { return nil }
            return days == 1 ? "Within your target today." : "Within your target \(days) days in a row."
        default:
            return nil
        }
    }

    private var caption: String {
        let total = freeDays.count
        let totalLine = freeDays.first.map {
            "\(total) smoke-free \(total == 1 ? "day" : "days") since \(ProgressFormat.day($0)). That total never resets."
        } ?? ""
        switch state {
        case .notStarted:
            return "Check in smoke-free this evening and your first run begins."
        case let .running(days, best, _):
            return best > 0 && days > best
                ? "Your old best was \(ProgressFormat.days(best)). Every day from here sets a new one."
                : totalLine
        case let .restartingToday(last, _), let .restartsTomorrow(last, _):
            let lastRun = last > 0 ? "Your last run was \(ProgressFormat.days(last)). " : ""
            return lastRun + "Your \(total) smoke-free \(total == 1 ? "day stays" : "days stay") yours, and the slip is in your history to learn from."
        case let .onPlan(_, target, quitDate):
            let targetLine = target.map { "Today's target is \(Int($0.rounded())) cigarettes. " } ?? ""
            return targetLine + "Quit date: \(quitDate.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))."
        }
    }

    private var teoAsset: String {
        switch state {
        case .notStarted: return "TeoWaiting"
        case .restartingToday, .restartsTomorrow: return "TeoStanding"
        case .running: return isNewBest ? "TeoPlayful" : "TeoWalking"
        case .onPlan: return "TeoWalking"
        }
    }

    @ViewBuilder
    private var track: some View {
        switch state {
        case let .running(days, best, _) where best > 0 && days <= best:
            let target = best + 1
            let left = target - days
            VStack(spacing: Spacing.sm) {
                if target <= 14 {
                    HStack(spacing: Spacing.xs) {
                        ForEach(0..<target, id: \.self) { index in
                            if index == target - 1 {
                                Capsule()
                                    .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                                    .foregroundColor(QuitTheme.cocoa.opacity(0.4))
                            } else {
                                Capsule().fill(index < days ? QuitTheme.sage : QuitTheme.sage.opacity(0.32))
                            }
                        }
                    }
                    .frame(height: 14)
                    .accessibilityHidden(true)
                } else {
                    ProgressBar(fraction: Double(days) / Double(target), height: 14)
                }
                HStack {
                    Text(left == 1 ? "1 more day to a new best" : "\(left) more days to a new best")
                        .foregroundColor(QuitTheme.muted)
                    Spacer(minLength: Spacing.sm)
                    if let date = input.calendar.date(byAdding: .day, value: left, to: input.now) {
                        Text(ProgressFormat.weekdayDay(date)).foregroundColor(QuitTheme.cocoa)
                    }
                }
                .font(.quitLabel)
            }
            .padding(.top, Spacing.md)
        case .running:
            ProgressBar(fraction: 1, height: 14).padding(.top, Spacing.md)
        case .notStarted, .restartingToday, .restartsTomorrow:
            ProgressBar(fraction: 0, height: 14).padding(.top, Spacing.md)
        case .onPlan:
            EmptyView()
        }
    }
}

// MARK: - Runs

struct RunsView: View {
    @EnvironmentObject private var store: TeoPateoStore

    var body: some View {
        let input = store.progressInput
        let runs = ProgressEngine.runs(input)
        let rescue = ProgressEngine.rescueRun(input)
        RootScreen {
            RunHeroView(input: input)
            if !runs.isEmpty {
                lastRuns(Array(runs.suffix(4)), input: input)
            }
            rescueRun(rescue, calendar: input.calendar)
            howRunsWork(total: ProgressEngine.smokeFreeDays(input).count)
        }
        .clipped()
        .navigationTitle("Your runs")
        .navigationBarTitleDisplayMode(.inline)
        .insightsNavigationStyle()
    }

    private func lastRuns(_ runs: [SmokeFreeRun], input: ProgressInput) -> some View {
        let longest = runs.map(\.days).max() ?? 1
        let best = ProgressEngine.runs(input).map(\.days).max() ?? 0
        let slips = runs.filter { !$0.isCurrent }.compactMap { input.calendar.date(byAdding: .day, value: 1, to: $0.end) }
        return VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Your last runs").typeSection()
            ForEach(runs) { run in
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    HStack(spacing: Spacing.sm) {
                        Text(range(run, input.calendar)).font(.quitSubheadBold).foregroundColor(QuitTheme.ink)
                        Spacer(minLength: Spacing.sm)
                        if run.days == best && runs.count > 1 { ProgressChip(text: "Best") }
                        Text(ProgressFormat.days(run.days)).font(.quitHeadline).foregroundColor(QuitTheme.ink)
                    }
                    ProgressBar(fraction: Double(run.days) / Double(max(longest, 1)), fill: run.isCurrent ? QuitTheme.cocoa : QuitTheme.sage)
                }
                .accessibilityElement(children: .combine)
            }
            if let lastSlip = slips.last {
                Text(slipLine(slips)).typeBodySecondary().fixedSize(horizontal: false, vertical: true)
                NavigationLink("See what happened") { HistoryTimelineView(day: lastSlip) }
                    .buttonStyle(QuietButtonStyle())
            }
        }
        .quietCard()
    }

    private func range(_ run: SmokeFreeRun, _ calendar: Calendar) -> String {
        if run.isCurrent {
            return calendar.isDateInToday(run.start) ? "Today" : "\(ProgressFormat.day(run.start)) – now"
        }
        return run.start == run.end ? ProgressFormat.day(run.start) : "\(ProgressFormat.day(run.start)) – \(ProgressFormat.day(run.end))"
    }

    private func slipLine(_ slips: [Date]) -> String {
        let days = slips.map(ProgressFormat.day)
        switch days.count {
        case 1: return "Slip on \(days[0]). You kept going."
        case 2: return "Slips on \(days[0]) and \(days[1]). You kept going both times."
        default: return "\(days.count) slips, and you kept going every time."
        }
    }

    private func rescueRun(_ rescue: RescueRun, calendar: Calendar) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text("Rescue run").font(.quitLabel).foregroundColor(QuitTheme.muted)
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                Text(rescue.current == 1 ? "1 craving in a row" : "\(rescue.current) cravings in a row")
                    .font(.quitTitle)
                    .foregroundColor(QuitTheme.ink)
                if rescue.isNewBest { ProgressChip(text: "New best") }
            }
            if rescue.recentOutcomes.isEmpty {
                Text("Ride out a craving with the rescue timer and this run begins.").typeBodySecondary()
            } else {
                HStack(spacing: 6) {
                    ForEach(Array(rescue.recentOutcomes.enumerated()), id: \.offset) { _, handled in
                        Circle()
                            .fill(handled ? QuitTheme.sage : Color.clear)
                            .overlay(Circle().strokeBorder(handled ? Color.clear : QuitTheme.muted, lineWidth: 2))
                            .frame(width: 14, height: 14)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Last \(rescue.recentOutcomes.count) cravings: \(rescue.recentOutcomes.filter { $0 }.count) handled, \(rescue.recentOutcomes.filter { !$0 }.count) ended in smoking")
            }
            if let last = rescue.lastHandledAt {
                Text("Last one \(ProgressFormat.dayAndTime(last, calendar: calendar))")
                    .font(.quitLabel)
                    .foregroundColor(QuitTheme.muted)
            }
        }
        .quietCard()
    }

    private func howRunsWork(total: Int) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text("How runs work").typeSection()
            rule("calendar", "A run counts the days since your last logged cigarette.")
            rule("leaf", "A slip ends a run, not your progress. Your \(total) smoke-free \(total == 1 ? "day stays" : "days stay") yours.")
            rule("checkmark.circle", "Missing a check-in never breaks a run.")
        }
    }

    private func rule(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.smd) {
            Image(systemName: symbol).foregroundColor(QuitTheme.cocoa).frame(width: 24).accessibilityHidden(true)
            Text(text).typeBody().fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Records

struct RecordsView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let input = store.progressInput
        let records = ProgressEngine.records(input)
        RootScreen {
            HStack(alignment: .bottom) {
                Text("Race your\npast self.").typeDisplay()
                Spacer(minLength: 0)
                if !dynamicTypeSize.isAccessibilitySize {
                    Image("TeoPlayful").resizable().scaledToFit().frame(width: 110).accessibilityHidden(true)
                }
            }
            Text("In a race right now").typeSection()
            VStack(alignment: .leading, spacing: 0) {
                cravingRace(records.rescue)
                Divider().padding(.vertical, Spacing.md)
                NavigationLink { RunsView() } label: {
                    runRace(now: records.runNow, best: records.runPreviousBest, input: input)
                }
                .buttonStyle(PressFeedbackButtonStyle())
            }
            .quietCard()
            VStack(alignment: .leading, spacing: 2) {
                Text("On the shelf").typeSection()
                Text("Standing records, until you beat them").font(.quitLabel).foregroundColor(QuitTheme.muted)
            }
            shelf(records)
            if !records.recentlyBroken.isEmpty {
                Text("Recently broken").typeSection()
                VStack(spacing: 0) {
                    ForEach(records.recentlyBroken) { record in
                        brokenRow(record, calendar: input.calendar)
                        if record != records.recentlyBroken.last { Divider() }
                    }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.xs)
                .background(QuitSurface())
            }
        }
        .clipped()
        .navigationTitle("Personal records")
        .navigationBarTitleDisplayMode(.inline)
        .insightsNavigationStyle()
    }

    private func cravingRace(_ rescue: RescueRun) -> some View {
        let now = rescue.current
        let best = rescue.previousBest
        let caption: String
        if best == 0 {
            caption = "Your first streak. Every craving you handle adds to it."
        } else if now > best {
            caption = "Still going. Every craving you handle adds to it."
        } else {
            caption = best - now + 1 == 1 ? "1 more to pass it." : "\(best - now + 1) more to pass it."
        }
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Cravings handled in a row").font(.quitHeadline).foregroundColor(QuitTheme.ink)
                Spacer(minLength: Spacing.sm)
                if rescue.isNewBest { ProgressChip(text: "New best") }
            }
            lanes(now: now, best: best, solid: QuitTheme.cocoa)
            Text(caption).font(.quitLabel).foregroundColor(QuitTheme.muted).padding(.top, Spacing.sm)
        }
    }

    private func runRace(now: Int, best: Int, input: ProgressInput) -> some View {
        let caption: String
        if best == 0 {
            caption = "Your first run. Every smoke-free day adds to it."
        } else if now > best {
            caption = "You're past it. Every day sets a new best."
        } else {
            let left = best - now + 1
            let date = input.calendar.date(byAdding: .day, value: left, to: input.now) ?? input.now
            caption = "\(left == 1 ? "1 more day" : "\(left) more days") to pass it: \(ProgressFormat.weekdayDay(date))."
        }
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Longest smoke-free run").font(.quitHeadline).foregroundColor(QuitTheme.ink)
                Spacer(minLength: Spacing.sm)
                Image(systemName: "chevron.right").font(.quitCaption).foregroundColor(QuitTheme.muted)
            }
            lanes(now: now, best: best, solid: QuitTheme.sage)
            Text(caption).font(.quitLabel).foregroundColor(QuitTheme.ink).padding(.top, Spacing.sm)
        }
        .contentShape(Rectangle())
    }

    private func lanes(now: Int, best: Int, solid: Color) -> some View {
        let scale = max(now, best, 1)
        return VStack(spacing: 0) {
            lane("Best", value: best, scale: scale, solid: nil)
            lane("Now", value: now, scale: scale, solid: solid)
        }
        .padding(.top, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Best \(best), now \(now)")
    }

    private func lane(_ who: String, value: Int, scale: Int, solid: Color?) -> some View {
        HStack(spacing: 10) {
            Text(who).font(.quitCaption).foregroundColor(solid == nil ? QuitTheme.muted : QuitTheme.ink).frame(width: 44, alignment: .leading)
            GeometryReader { proxy in
                let width = proxy.size.width * CGFloat(value) / CGFloat(scale)
                ZStack(alignment: .leading) {
                    Capsule().fill(QuitTheme.ink.opacity(0.06))
                    if let solid {
                        if value > 0 { Capsule().fill(solid).frame(width: max(width, 14)) }
                    } else if value > 0 {
                        Capsule()
                            .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                            .foregroundColor(QuitTheme.ink.opacity(0.38))
                            .frame(width: max(width, 14))
                    }
                }
            }
            .frame(height: 14)
            Text("\(value)")
                .font(.quitHeadline)
                .monospacedDigit()
                .foregroundColor(solid == nil ? QuitTheme.muted : QuitTheme.ink)
                .frame(width: 44, alignment: .trailing)
        }
        .frame(minHeight: 30)
    }

    private func shelf(_ records: ProgressRecords) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(["ShelfMedal", "ShelfTrophy", "ShelfCoins"], id: \.self) { name in
                    Image(name).frame(maxWidth: .infinity).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, Spacing.xs)
            RoundedRectangle(cornerRadius: 4).fill(QuitTheme.ink.opacity(0.18)).frame(height: 8).accessibilityHidden(true)
            HStack(alignment: .top, spacing: Spacing.sm) {
                shelfTag(
                    value: records.calmStretch.map { ProgressFormat.hours($0.hours) } ?? "–",
                    unit: nil,
                    name: "Calm stretch",
                    detail: records.calmStretch.map { stretch in
                        Calendar.current.isDate(stretch.start, inSameDayAs: stretch.end)
                            ? ProgressFormat.day(stretch.start)
                            : "\(ProgressFormat.day(stretch.start)) – \(ProgressFormat.day(stretch.end))"
                    } ?? "Not yet"
                )
                shelfTag(
                    value: records.calmestWeek.map { "\(Int($0.value))" } ?? "–",
                    unit: records.calmestWeek.map { $0.value == 1 ? "craving" : "cravings" },
                    name: "Calmest week",
                    detail: records.calmestWeek.map { "Week of \(ProgressFormat.day($0.weekStart))" } ?? "Not yet"
                )
                shelfTag(
                    value: records.bestWeekSaved.map { ProgressFormat.money($0.value) } ?? "–",
                    unit: nil,
                    name: "Best week saved",
                    detail: records.bestWeekSaved.map { "Week of \(ProgressFormat.day($0.weekStart))" } ?? "Not yet"
                )
            }
            .padding(.top, 14)
        }
        .padding(EdgeInsets(top: 20, leading: Spacing.md, bottom: Spacing.md, trailing: Spacing.md))
        .background(QuitSurface(cornerRadius: 22))
    }

    private func shelfTag(value: String, unit: String?, name: String, detail: String) -> some View {
        VStack(spacing: 2) {
            (Text(value).font(.quitTitle).foregroundColor(QuitTheme.ink)
                + Text(unit.map { " \($0)" } ?? "").font(.quitLabel).foregroundColor(QuitTheme.muted))
            Text(name).font(.quitCaption).foregroundColor(QuitTheme.ink)
            Text(detail).font(.quitCaptionRegular).foregroundColor(QuitTheme.muted)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func brokenRow(_ record: BrokenRecord, calendar: Calendar) -> some View {
        HStack(spacing: Spacing.smd) {
            Text(calendar.isDateInToday(record.date) ? "Today" : ProgressFormat.day(record.date))
                .font(.quitCaption)
                .foregroundColor(QuitTheme.muted)
                .frame(width: 56, alignment: .leading)
            Text(record.kind.title)
                .font(.quitSubheadBold)
                .foregroundColor(QuitTheme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(format(record.from, record.kind)) → ").font(.quitSubheadBold).foregroundColor(QuitTheme.muted)
                + Text(format(record.to, record.kind)).font(.quitHeadline).foregroundColor(QuitTheme.ink)
        }
        .frame(minHeight: 60)
        .accessibilityElement(children: .combine)
    }

    private func format(_ value: Double, _ kind: RecordKind) -> String {
        switch kind {
        case .calmStretch: return ProgressFormat.hours(value)
        case .bestWeekSaved: return ProgressFormat.money(value)
        case .cravingsInARow, .smokeFreeRun, .calmestWeek: return "\(Int(value))"
        }
    }
}

// MARK: - Milestones

struct MilestonesView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @State private var selected: MilestoneStatus?

    var body: some View {
        let all = ProgressEngine.statuses(store.progressInput, earned: store.earnedMilestones)
        let earnedCount = all.filter(\.isEarned).count
        RootScreen {
            Text(earnedCount == 1 ? "1 earned." : "\(earnedCount) earned.").typeDisplay()
            Text("Each one is saved with the day you earned it. A slip never takes one away.").typeBodySecondary()
            summary(all)
            daysSection(statuses(in: .smokeFreeDays, all))
            cravingsSection(statuses(in: .cravings, all))
            moneySection(statuses(in: .money, all))
            checklist(.practice, statuses(in: .practice, all))
            let triggers = statuses(in: .triggers, all)
            if !triggers.isEmpty { checklist(.triggers, triggers) }
        }
        .clipped()
        .navigationTitle("Milestones")
        .navigationBarTitleDisplayMode(.inline)
        .insightsNavigationStyle()
        .sheet(item: $selected) { status in
            MilestoneDetailSheet(status: status).environmentObject(store)
        }
    }

    private func summary(_ all: [MilestoneStatus]) -> some View {
        HStack(spacing: Spacing.sm) {
            ForEach([MilestoneCategory.smokeFreeDays, .cravings, .money, .practice]) { category in
                VStack(spacing: 2) {
                    Image(systemName: category.symbol).font(.quitSubheadBold).foregroundColor(QuitTheme.cocoa)
                    Text("\(all.filter { $0.definition.category == category && $0.isEarned }.count)")
                        .font(.quitTitle).foregroundColor(QuitTheme.ink)
                    Text(category.shortTitle).font(.quitCaption).foregroundColor(QuitTheme.muted)
                }
                .frame(maxWidth: .infinity, minHeight: 84)
                .background(category.tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(QuitTheme.line, lineWidth: category == .practice || category == .money ? 1 : 0))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func count(_ statuses: [MilestoneStatus]) -> String {
        "\(statuses.filter(\.isEarned).count) of \(statuses.count)"
    }

    private func daysSection(_ statuses: [MilestoneStatus]) -> some View {
        let next = statuses.first { !$0.isEarned }
        return VStack(alignment: .leading, spacing: Spacing.md) {
            CategoryHeader(category: .smokeFreeDays, count: count(statuses))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.sm), count: 3), spacing: Spacing.sm) {
                ForEach(statuses) { status in
                    let isNext = status.id == next?.id
                    Button { selected = status } label: {
                        VStack(spacing: Spacing.sm) {
                            Text(status.definition.label).font(.quitHeadline)
                                .foregroundColor(status.isEarned || isNext ? QuitTheme.ink : QuitTheme.muted)
                            if status.isEarned {
                                Image(systemName: "checkmark.circle.fill").font(.quitSection).foregroundColor(QuitTheme.sage)
                            } else if isNext {
                                ProgressBar(fraction: status.fraction, height: 5, fill: QuitTheme.cocoa, track: QuitTheme.ink.opacity(0.1))
                                    .frame(width: 56)
                                    .frame(height: 22)
                            } else {
                                Color.clear.frame(height: 22)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 84)
                        .background(status.isEarned || isNext ? QuitTheme.paper : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(tileBorder(earned: status.isEarned, next: isNext))
                    }
                    .buttonStyle(PressFeedbackButtonStyle())
                    .disabled(!status.isEarned)
                    .accessibilityLabel(status.definition.label)
                    .accessibilityValue(status.isEarned ? "Earned" : isNext ? ProgressFormat.remaining(status) : "Not yet")
                }
            }
        }
        .padding(Spacing.md)
        .background(MilestoneCategory.smokeFreeDays.tint, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    @ViewBuilder
    private func tileBorder(earned: Bool, next: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        if earned {
            shape.strokeBorder(QuitTheme.line, lineWidth: 1)
        } else if next {
            shape.strokeBorder(QuitTheme.sage, lineWidth: 2)
        } else {
            shape.strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).foregroundColor(QuitTheme.ink.opacity(0.25))
        }
    }

    private func cravingsSection(_ statuses: [MilestoneStatus]) -> some View {
        let handled = Int(statuses.first?.value ?? 0)
        let earned = statuses.filter(\.isEarned).count
        let next = statuses.first { !$0.isEarned }
        var filled = Double(max(0, earned - 1))
        if earned > 0, let next, let previous = statuses.last(where: \.isEarned) {
            let span = next.definition.threshold - previous.definition.threshold
            filled += span > 0 ? min(1, (next.value - previous.definition.threshold) / span) : 0
        }
        let stops = statuses.map { status -> StopTrack.Stop in
            let isNext = status.id == next?.id
            return StopTrack.Stop(
                id: status.id,
                title: "\(Int(status.definition.threshold))",
                detail: isNext ? ProgressFormat.remaining(status) : nil,
                mark: status.isEarned ? .done : isNext ? .next : .locked
            )
        }
        return VStack(alignment: .leading, spacing: Spacing.md) {
            CategoryHeader(category: .cravings, count: count(statuses), big: "\(handled)")
            StopTrack(stops: stops, filled: filled) { id in
                selected = statuses.first { $0.id == id }
            }
        }
        .padding(Spacing.md)
        .background(QuitTheme.peach, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func moneySection(_ statuses: [MilestoneStatus]) -> some View {
        let next = statuses.first { !$0.isEarned }
        let goalTitle = store.savingsGoal?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return VStack(alignment: .leading, spacing: 0) {
            CategoryHeader(category: .money, count: count(statuses), big: ProgressFormat.money(statuses.first?.value ?? 0))
            if let next {
                HStack {
                    Text(goalTitle.isEmpty ? "Next goal" : goalTitle).font(.quitSubheadBold)
                    Spacer(minLength: Spacing.sm)
                    Text(ProgressFormat.money(next.definition.threshold)).font(.quitSubheadBold)
                }
                .foregroundColor(QuitTheme.ink)
                .padding(.top, 14)
                ProgressBar(fraction: next.fraction, height: 14, fill: QuitTheme.cocoa, track: QuitTheme.ink.opacity(0.08))
                    .padding(.top, Spacing.sm)
                Text(ProgressFormat.remaining(next)).font(.quitLabel).foregroundColor(QuitTheme.muted).padding(.top, Spacing.sm)
            }
            HStack(spacing: Spacing.sm) {
                ForEach(statuses.filter { $0.id != next?.id }) { status in
                    Button { selected = status } label: {
                        HStack(spacing: Spacing.xs) {
                            if status.isEarned { Image(systemName: "checkmark").font(.quitCaption) }
                            Text(status.definition.label).font(.quitCaption)
                        }
                        .foregroundColor(status.isEarned ? QuitTheme.onSage : QuitTheme.muted)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 30)
                        .background(status.isEarned ? QuitTheme.sage : Color.clear, in: Capsule())
                        .overlay(Capsule().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])).foregroundColor(status.isEarned ? .clear : QuitTheme.ink.opacity(0.3)))
                    }
                    .buttonStyle(PressFeedbackButtonStyle())
                    .disabled(!status.isEarned)
                    .accessibilityValue(status.isEarned ? "Earned" : "Not yet")
                }
            }
            .padding(.top, 14)
        }
        .padding(Spacing.md)
        .background(QuitSurface(cornerRadius: 22))
    }

    private func checklist(_ category: MilestoneCategory, _ statuses: [MilestoneStatus]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            CategoryHeader(category: category, count: count(statuses))
            if category == .triggers {
                Text("For 5 cravings handled with the same trigger.").font(.quitLabel).foregroundColor(QuitTheme.muted)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.sm), GridItem(.flexible(), spacing: Spacing.sm)], spacing: Spacing.sm) {
                ForEach(statuses) { status in
                    Button { selected = status } label: {
                        HStack(alignment: .top, spacing: 10) {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(status.isEarned ? QuitTheme.sage : Color.clear)
                                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(status.isEarned ? .clear : QuitTheme.ink.opacity(0.25), lineWidth: 1.5))
                                .overlay(Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundColor(QuitTheme.onSage).opacity(status.isEarned ? 1 : 0))
                                .frame(width: 24, height: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(status.definition.label).font(.quitSubheadBold).foregroundColor(QuitTheme.ink)
                                if !status.isEarned && status.definition.threshold > 1 {
                                    Text("\(Int(min(status.value, status.definition.threshold))) of \(Int(status.definition.threshold))")
                                        .font(.quitLabel).foregroundColor(QuitTheme.muted)
                                }
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .padding(Spacing.smd)
                        .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
                        .background(status.isEarned ? QuitTheme.paper : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(QuitTheme.line, lineWidth: 1))
                    }
                    .buttonStyle(PressFeedbackButtonStyle())
                    .disabled(!status.isEarned)
                    .accessibilityValue(status.isEarned ? "Earned" : "Not yet")
                }
            }
        }
        .padding(.top, Spacing.sm)
    }
}

// MARK: - Badges

struct BadgesView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @State private var selected: MilestoneStatus?

    var body: some View {
        let all = ProgressEngine.statuses(store.progressInput, earned: store.earnedMilestones)
        let earned = all.filter(\.isEarned)
        RootScreen {
            Text(earned.count == 1 ? "1 collected." : "\(earned.count) collected.").typeDisplay()
            Text("Teo gets a new piece for every step forward.").typeBodySecondary()
            if let newest = earned.max(by: { ($0.earnedAt ?? .distantPast) < ($1.earnedAt ?? .distantPast) }) {
                Button { selected = newest } label: {
                    VStack(spacing: 2) {
                        BadgeArt(definition: newest.definition, silhouette: newest.definition.badgeName == nil).frame(width: 250)
                        Text("Newest").font(.quitLabel).foregroundColor(QuitTheme.muted).padding(.top, Spacing.xs)
                        Text(newest.definition.displayName).font(.quitSection).foregroundColor(QuitTheme.ink)
                        Text("\(ProgressFormat.goalTitle(newest.definition)) · \(ProgressFormat.day(newest.earnedAt ?? Date()))")
                            .font(.quitSubhead).foregroundColor(QuitTheme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(Spacing.md)
                    .background(QuitSurface(cornerRadius: 22))
                }
                .buttonStyle(PressFeedbackButtonStyle())
                .accessibilityLabel("Newest badge: \(newest.definition.displayName), \(ProgressFormat.goalTitle(newest.definition)). Opens the milestone.")
            }
            ForEach(MilestoneCategory.allCases) { category in
                let group = statuses(in: category, all)
                if !group.isEmpty { section(category, group) }
            }
        }
        .clipped()
        .navigationTitle("Badges")
        .navigationBarTitleDisplayMode(.inline)
        .insightsNavigationStyle()
        .sheet(item: $selected) { status in
            MilestoneDetailSheet(status: status).environmentObject(store)
        }
    }

    private func section(_ category: MilestoneCategory, _ group: [MilestoneStatus]) -> some View {
        let next = group.first { !$0.isEarned }
        return VStack(alignment: .leading, spacing: Spacing.smd) {
            CategoryHeader(category: category, count: "\(group.filter(\.isEarned).count) of \(group.count)")
            if category == .triggers {
                Text("For 5 cravings handled with the same trigger.").font(.quitLabel).foregroundColor(QuitTheme.muted)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.sm), count: 3), spacing: Spacing.sm) {
                ForEach(group) { status in
                    tile(status, isNext: status.id == next?.id)
                }
            }
        }
        .padding(.top, Spacing.sm)
    }

    private func tile(_ status: MilestoneStatus, isNext: Bool) -> some View {
        let definition = status.definition
        let shape = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        return Button { selected = status } label: {
            VStack(spacing: 2) {
                BadgeArt(definition: definition, silhouette: !status.isEarned || definition.badgeName == nil)
                Text(status.isEarned || isNext ? definition.displayName : definition.label)
                    .font(.quitSubheadBold)
                    .foregroundColor(status.isEarned || isNext ? QuitTheme.ink : QuitTheme.ink.opacity(0.5))
                    .padding(.top, Spacing.xs)
                if status.isEarned {
                    Text(definition.badgeName == nil ? "Art to come" : definition.category == .money ? "\(definition.label) saved" : definition.label)
                        .font(.quitCaptionRegular).foregroundColor(QuitTheme.muted)
                } else if isNext {
                    ProgressBar(fraction: status.fraction, height: 5, fill: QuitTheme.cocoa, track: QuitTheme.ink.opacity(0.1))
                        .frame(width: 56)
                        .padding(.vertical, Spacing.xs)
                    Text(definition.category == .triggers ? definition.label : ProgressFormat.remaining(status))
                        .font(.quitCaptionRegular).foregroundColor(QuitTheme.muted)
                }
            }
            .multilineTextAlignment(.center)
            .padding(EdgeInsets(top: Spacing.sm, leading: 6, bottom: Spacing.smd, trailing: 6))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(status.isEarned || isNext ? QuitTheme.paper : Color.clear, in: shape)
            .overlay(
                Group {
                    if status.isEarned {
                        shape.strokeBorder(QuitTheme.line, lineWidth: 1)
                    } else if isNext {
                        shape.strokeBorder(QuitTheme.sage, lineWidth: 2)
                    } else {
                        shape.strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).foregroundColor(QuitTheme.ink.opacity(0.28))
                    }
                }
            )
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .disabled(!status.isEarned)
        .accessibilityElement(children: .combine)
        .accessibilityValue(status.isEarned ? "Earned" : isNext ? ProgressFormat.remaining(status) : "Not yet")
    }
}

// MARK: - Milestone detail

struct MilestoneDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: TeoPateoStore
    @State private var isSharing = false
    let status: MilestoneStatus

    var body: some View {
        let definition = status.definition
        let earnedAt = status.earnedAt ?? Date()
        let input = store.progressInput
        let gains = ProgressEngine.gains(input.asOf(earnedAt))
        ZStack(alignment: .topTrailing) {
            QuitTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 0) {
                    BadgeArt(definition: definition, silhouette: definition.badgeName == nil)
                        .frame(maxWidth: 300)
                        .padding(.top, Spacing.lg)
                    Text("\(definition.badgeName.map { "\($0) · " } ?? "")Earned \(earnedAt.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))")
                        .font(.quitLabel)
                        .foregroundColor(QuitTheme.muted)
                        .padding(.top, 14)
                    Text(definition.title)
                        .typeDisplay()
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                    gainsGrid(gains)
                        .padding(.top, Spacing.lg)
                    path(input: input)
                    reason
                    Button("Share this milestone") { isSharing = true }
                        .buttonStyle(PrimaryActionButtonStyle(symbol: "square.and.arrow.up"))
                        .padding(.top, Spacing.lg)
                        .padding(.bottom, Spacing.xl)
                }
                .padding(.horizontal, 20)
            }
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.quitHeadline)
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: 44, height: 44)
                    .background(QuitTheme.paper, in: Circle())
            }
            .accessibilityLabel("Close")
            .padding(Spacing.md)
        }
        .sheet(isPresented: $isSharing) {
            CravingSupportShareSheet(text: "\(definition.title) Quitting one day at a time with TeoPateo.")
        }
    }

    private func gainsGrid(_ gains: MilestoneGains) -> some View {
        let activity = gains.mostHelpfulActivityID.flatMap { id in store.replacementActivities.first { $0.id == id }?.title }
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.sm), GridItem(.flexible(), spacing: Spacing.sm)], spacing: Spacing.sm) {
            gainTile("leaf", "\(gains.cigarettesAvoided)", "cigarettes not smoked", fill: QuitTheme.sage.opacity(0.45))
            gainTile("wind", "\(gains.cravingsHandled)", gains.cravingsHandled == 1 ? "craving you rode out" : "cravings you rode out", fill: QuitTheme.peach)
            gainTile("dollarsign.circle", ProgressFormat.money(gains.moneySaved), "kept in your pocket", fill: QuitTheme.paper, bordered: true)
            if let activity {
                gainTile("figure.walk", activity, "helped you most", fill: .clear, bordered: true)
            }
        }
    }

    private func gainTile(_ symbol: String, _ value: String, _ text: String, fill: Color, bordered: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: symbol)
                .font(.quitSubheadBold)
                .foregroundColor(QuitTheme.cocoa)
                .frame(width: 32, height: 32)
                .background(QuitTheme.paper.opacity(0.7), in: Circle())
                .accessibilityHidden(true)
            Text(value).font(.quitTitle).foregroundColor(QuitTheme.ink).lineLimit(2).minimumScaleFactor(0.7).padding(.top, Spacing.sm)
            Text(text).font(.quitLabel).foregroundColor(QuitTheme.muted)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(fill, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(QuitTheme.line, lineWidth: bordered ? 1 : 0))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func path(input: ProgressInput) -> some View {
        let all = ProgressEngine.statuses(input, earned: store.earnedMilestones)
        let group = statuses(in: status.definition.category, all)
        // Only tiered categories form a path; practice and trigger badges stand alone.
        let isTiered = [.smokeFreeDays, .cravings, .money].contains(status.definition.category)
        if isTiered, group.count > 1, let index = group.firstIndex(where: { $0.id == status.id }) {
            let earlier = group[..<index].filter(\.isEarned).suffix(3)
            let next = group.indices.contains(index + 1) ? group[index + 1] : nil
            let shown = Array(earlier) + [status] + (next.map { [$0] } ?? [])
            let stops = shown.map { item -> StopTrack.Stop in
                let isThis = item.id == status.id
                let detail = item.earnedAt.map(ProgressFormat.day) ?? ProgressFormat.until(item)
                return StopTrack.Stop(
                    id: item.id,
                    title: item.definition.label,
                    detail: detail,
                    mark: isThis ? .current : item.isEarned ? .done : .next
                )
            }
            VStack(alignment: .leading, spacing: Spacing.md) {
                Text("How you got here").typeSection()
                StopTrack(stops: stops, filled: Double(earlier.count))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 26)
        }
    }

    @ViewBuilder
    private var reason: some View {
        if let text = (store.userReasons.first(where: \.isPrimary) ?? store.userReasons.first)?.text {
            HStack(alignment: .top, spacing: Spacing.smd) {
                Image(systemName: "heart").font(.quitHeadline).foregroundColor(QuitTheme.cocoa).accessibilityHidden(true)
                Text(text).font(.quitHeadline).foregroundColor(QuitTheme.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(Spacing.md)
            .background(QuitTheme.peach, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .padding(.top, 20)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Your reason: \(text)")
        }
    }
}

// MARK: - Earned moment

struct MilestoneEarnedView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @State private var isSharing = false
    let milestones: [MilestoneDefinition]
    let onDone: () -> Void

    /// The badge with art from the most visible category leads; the rest are listed under it.
    private var primary: MilestoneDefinition? {
        let ordered = milestones.sorted {
            (MilestoneCategory.allCases.firstIndex(of: $0.category) ?? 0) < (MilestoneCategory.allCases.firstIndex(of: $1.category) ?? 0)
        }
        return ordered.first { $0.badgeName != nil } ?? ordered.first
    }

    var body: some View {
        ZStack {
            QuitTheme.background.ignoresSafeArea()
            if let primary {
                ScrollView {
                    VStack(spacing: 0) {
                        BadgeArt(definition: primary, silhouette: primary.badgeName == nil)
                            .frame(maxWidth: 300)
                        Text(primary.badgeName.map { "New badge: \($0)" } ?? "New milestone")
                            .font(.quitLabel)
                            .foregroundColor(QuitTheme.muted)
                            .padding(.top, 20)
                        Text(primary.title)
                            .typeDisplay()
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, Spacing.sm)
                        Text(context(for: primary))
                            .typeBody()
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, Spacing.smd)
                        let others = milestones.filter { $0.id != primary.id }
                        if !others.isEmpty {
                            HStack(spacing: 10) {
                                Image(systemName: "checkmark.seal").foregroundColor(QuitTheme.cocoa).accessibilityHidden(true)
                                Text("Also earned: \(others.map(ProgressFormat.goalTitle).joined(separator: ", "))")
                                    .font(.quitSubheadBold)
                                    .foregroundColor(QuitTheme.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 13)
                            .background(QuitSurface(cornerRadius: 24))
                            .padding(.top, Spacing.lg)
                        }
                        Button("Keep going") { onDone() }
                            .buttonStyle(PrimaryActionButtonStyle())
                            .padding(.top, Spacing.xl)
                            .accessibilityIdentifier("milestone-earned-done")
                        Button("Share this milestone") { isSharing = true }
                            .buttonStyle(QuietButtonStyle())
                            .fixedSize()
                            .padding(.top, Spacing.smd)
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 48)
                    .frame(maxWidth: .infinity)
                }
                .sheet(isPresented: $isSharing) {
                    CravingSupportShareSheet(text: "\(primary.title) Quitting one day at a time with TeoPateo.")
                }
            }
        }
        .onAppear { Haptics.success() }
    }

    private func context(for definition: MilestoneDefinition) -> String {
        let input = store.progressInput
        let count = Int(definition.threshold)
        switch definition.category {
        case .smokeFreeDays:
            guard count > 1, let first = ProgressEngine.smokeFreeDays(input).first else {
                return "Every run starts with one day."
            }
            return "That makes \(count) smoke-free days since \(ProgressFormat.day(first))."
        case .cravings:
            return count == 1 ? "You rode out a craving without smoking." : "That's \(count) cravings you rode out without smoking."
        case .money:
            return "About \(ProgressFormat.money(ProgressEngine.moneySaved(input))) kept in your pocket so far."
        case .practice:
            switch definition.id {
            case "practice.plan": return "Your plan is ready for the moments that matter."
            case "practice.reason": return "Your reason is saved for the hard moments."
            case "practice.checkIns": return "Seven days of noticing how it went."
            case "practice.backAfterSlip": return "A slip didn't stop you. You checked in smoke-free again."
            case "practice.rescueTimers": return "Ten times you gave a craving the rescue timer."
            default: return "Five different ways through a craving."
            }
        case .triggers:
            return "\(definition.label) came up five times, and you handled it each time."
        }
    }
}
