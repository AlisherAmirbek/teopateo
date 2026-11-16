import SwiftUI
import UniformTypeIdentifiers

struct CravingActionProgress {
    var elapsed: TimeInterval = 0
    var startedAt: Date?
    var count = 0
    var markedDone = false

    func elapsed(at date: Date, duration: Int) -> TimeInterval {
        min(Double(duration), max(0, elapsed + (startedAt.map { date.timeIntervalSince($0) } ?? 0)))
    }

    mutating func pause(at date: Date, duration: Int) {
        elapsed = elapsed(at: date, duration: duration)
        startedAt = nil
    }
}

struct CravingActionsView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    var close: () -> Void
    var onUse: (ReplacementActivity) -> Void = { _ in }
    var recovered: (() -> Void)? = nil
    var slipped: (() -> Void)? = nil
    var checkIn: (() -> Void)? = nil
    var premium: (() -> Void)? = nil

    @State private var selectedID: UUID?
    @State private var progress = CravingActionProgress()
    @State private var showsWays = false
    @State private var showsManager = false
    @State private var showsSupport = false

    private var actions: [ReplacementActivity] { store.replacementActivities.filter(\.isEnabled) }
    private var selected: ReplacementActivity? { actions.first { $0.id == selectedID } ?? actions.first }

    var body: some View {
        GeometryReader { geometry in
            TimelineView(.animation(minimumInterval: !reduceMotion && selected?.actionConfiguration.kind == .breathing ? 1.0 / 60 : 1, paused: progress.startedAt == nil || scenePhase != .active)) { context in
                let action = selected
                let elapsed = progress.elapsed(at: context.date, duration: action?.durationSeconds ?? 60)
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        HStack {
                            Text("Craving support").font(.quitLabel).foregroundColor(QuitTheme.muted)
                            Spacer()
                            Button(action: close) {
                                Image(systemName: "xmark").font(.system(size: 20, weight: .semibold)).frame(width: 44, height: 44)
                            }
                            .accessibilityLabel("Close craving support")
                        }
                        headline(action)
                        Spacer(minLength: 8)
                        VStack(spacing: 18) {
                            illustration(action, elapsed: elapsed)
                                .frame(height: 196)
                                .frame(maxWidth: .infinity)
                            if let action, !action.instruction.isEmpty {
                                Text(action.instruction).font(.quitBody).foregroundColor(QuitTheme.muted)
                                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("craving-activity-instruction")
                            } else if action == nil {
                                Text("Keep a preset or add something of your own.").font(.quitBody).foregroundColor(QuitTheme.muted)
                            }
                        }
                        Spacer(minLength: 12)
                        HStack(spacing: 12) {
                            if let action {
                                Button { openWays() } label: {
                                    Label(action.title, systemImage: action.actionConfiguration.kind.symbol)
                                        .font(.quitHeadline).padding(.horizontal, 18).padding(.vertical, 14)
                                        .background(QuitTheme.sage.opacity(0.25), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                }
                                .accessibilityAddTraits(.isSelected)
                            }
                            Button { openWays() } label: {
                                Label("More ways", systemImage: "chevron.up").font(.quitChoice).frame(minHeight: 48)
                            }
                            .accessibilityIdentifier("craving-more-ways")
                        }
                        .frame(maxWidth: .infinity)
                        // Outcomes live on the rescue screen so every session has a visible ending.
                        if recovered != nil || slipped != nil {
                            VStack(spacing: 8) {
                                Text("How did it go?").font(.quitLabel).foregroundColor(QuitTheme.muted)
                                HStack(spacing: 12) {
                                    if let recovered {
                                        CravingOutcomeCard(title: "I got through it", symbol: "leaf.fill", tint: QuitTheme.sage, action: recovered)
                                    }
                                    if let slipped {
                                        CravingOutcomeCard(title: "I smoked", symbol: "smoke.fill", tint: QuitTheme.peach, action: slipped)
                                    }
                                }
                                .fixedSize(horizontal: false, vertical: true)  // both cards take the taller one's height
                            }
                            .frame(maxWidth: 420)
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.horizontal, 28).padding(.top, 8).padding(.bottom, 24)
                    .frame(maxWidth: 600)
                    .frame(minHeight: max(0, geometry.size.height - 160), alignment: .top)
                    .frame(maxWidth: .infinity)
                }
                .clipped()
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    ActionFooter(title: footerTitle(action, elapsed: elapsed), detail: action?.actionConfiguration.kind.isTimed == true ? timeRemaining(action!, elapsed: elapsed) : nil,
                                 symbol: progress.startedAt == nil ? "arrow.right" : "pause") {
                        advance(at: context.date)
                    }
                    .accessibilityIdentifier("craving-primary-action")
                }
                .onChange(of: action?.actionConfiguration.kind.isTimed == true && elapsed >= Double(action?.durationSeconds ?? 60)) { complete in
                    if complete && progress.startedAt != nil {
                        progress.pause(at: context.date, duration: action?.durationSeconds ?? 60)
                        Haptics.success()
                    }
                }
            }
        }
        .foregroundColor(QuitTheme.ink)
        .background(QuitTheme.background.ignoresSafeArea())
        .buttonStyle(PressFeedbackButtonStyle())
        .sheet(isPresented: $showsWays) {
            NavigationView { ways }
                .navigationViewStyle(.stack)
                .tint(QuitTheme.ink)
        }
        .sheet(isPresented: $showsManager) {
            NavigationView {
                CravingActionsManagerView()
                    .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Done") { showsManager = false } } }
            }
            .navigationViewStyle(.stack).tint(QuitTheme.ink)
        }
        .sheet(isPresented: $showsSupport) { CravingSupportShareSheet() }
        .onChange(of: store.replacementActivities) { _ in
            selectedID = selected?.id
            progress = CravingActionProgress()
        }
    }

    @ViewBuilder private func headline(_ action: ReplacementActivity?) -> some View {
        if action?.actionConfiguration.headline == "A little room\nto breathe." && !typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                Text("A little room")
                HStack(spacing: 9) {
                    Text("to")
                    Text("breathe.").background(alignment: .bottom) {
                        Capsule().fill(QuitTheme.peach).frame(height: 9).rotationEffect(.degrees(-2)).offset(y: -3)
                    }
                }
            }
            .font(.quitDisplay).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
        } else {
            Text(action?.actionConfiguration.headline ?? action?.title ?? "Choose your actions.")
                .font(.quitDisplay).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        }
    }

    @ViewBuilder private func illustration(_ action: ReplacementActivity?, elapsed: TimeInterval) -> some View {
        if let action {
            let kind = action.actionConfiguration.kind
            if kind == .breathing {
                let phase = CravingBreathingPhase(elapsed: elapsed)
                VStack(spacing: 4) {
                    CravingBreathingBloom(expansion: reduceMotion ? 0 : phase.expansion)
                        .frame(width: 186, height: 186).accessibilityHidden(true)
                    if reduceMotion {
                        Text(progress.startedAt == nil ? "At your own pace" : phase.isInhaling ? "Breathe in" : "Breathe out")
                            .font(.quitCaptionRegular).foregroundColor(QuitTheme.muted)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Breathing guide. In as the bloom opens, out as it settles.")
                .accessibilityValue(progress.startedAt == nil ? "Paused" : phase.isInhaling ? "Breathe in" : "Breathe out")
            } else if kind == .counter {
                VStack(spacing: 8) {
                    Text("\(max(0, action.actionConfiguration.repetitions - progress.count))")
                        .font(.system(size: 86, weight: .bold, design: .rounded)).monospacedDigit()
                    Text(progress.count >= action.actionConfiguration.repetitions ? "All noticed" : "left to notice").font(.quitSubhead)
                }
                .foregroundColor(QuitTheme.muted).accessibilityIdentifier("craving-counter")
            } else {
                CravingActionIllustration(category: action.category, kind: kind, done: progress.markedDone)
                    .accessibilityHidden(true)
            }
        } else {
            Image(systemName: "slider.horizontal.3").font(.system(size: 64, weight: .light)).foregroundColor(QuitTheme.sage)
        }
    }

    private var ways: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(actions) { action in
                    Button {
                        selectedID = action.id
                        progress = CravingActionProgress()
                        showsWays = false
                        Haptics.selection()
                    } label: {
                        HStack(spacing: 16) {
                            Image(systemName: action.actionConfiguration.kind.symbol).font(.system(size: 22)).frame(width: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(action.title).font(.quitHeadline)
                                Text(action.actionSummary).font(.quitSubhead).foregroundColor(QuitTheme.muted)
                            }
                            Spacer()
                            if action.id == selected?.id { Image(systemName: "checkmark").font(.system(size: 20, weight: .semibold)) }
                        }
                        .padding(.vertical, 14).contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("craving-choose-\(action.title)")
                }
                NavigationLink { CravingActionsManagerView() } label: {
                    Label("Your actions", systemImage: "slider.horizontal.3").font(.quitHeadline).frame(minHeight: 56)
                }.accessibilityIdentifier("craving-manage-actions")
                Divider().padding(.vertical, 8)
                Group {
                    if let checkIn { Button("Go to today's check-in") { showsWays = false; checkIn() } }
                    Button("Reach out to someone") { showsWays = false; showsSupport = true }
                    Link("Call 1-800-QUIT-NOW", destination: URL(string: "tel:18007848669")!)
                    if let premium { Button("More guided support") { showsWays = false; premium() } }
                }
                .buttonStyle(QuietButtonStyle())
            }
            .padding(24)
        }
        .multilineTextAlignment(.leading)
        .foregroundColor(QuitTheme.ink).background(QuitTheme.background.ignoresSafeArea())
        .navigationTitle("Find your way through.").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Done") { showsWays = false } } }
    }

    private func openWays() {
        progress.pause(at: Date(), duration: selected?.durationSeconds ?? 60)
        showsWays = true
    }

    private func timeRemaining(_ action: ReplacementActivity, elapsed: TimeInterval) -> String {
        let seconds = max(0, Int(ceil(Double(action.durationSeconds) - elapsed)))
        return "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
    }

    private func footerTitle(_ action: ReplacementActivity?, elapsed: TimeInterval) -> String {
        guard let action else { return "Your actions" }
        if action.actionConfiguration.kind.isTimed {
            if elapsed >= Double(action.durationSeconds) { return "Once more?" }
            if progress.startedAt != nil { return "Pause here" }
            if elapsed > 0 { return "Ready again?" }
        } else if progress.markedDone || progress.count >= action.actionConfiguration.repetitions {
            return "Another way"
        }
        return action.actionConfiguration.buttonTitle
    }

    private func advance(at date: Date) {
        guard let action = selected else { showsManager = true; return }
        let config = action.actionConfiguration
        if config.kind.isTimed {
            if progress.startedAt != nil {
                progress.pause(at: date, duration: action.durationSeconds)
            } else {
                if progress.elapsed >= Double(action.durationSeconds) { progress.elapsed = 0 }
                progress.startedAt = date
                onUse(action)
            }
        } else if progress.markedDone || progress.count >= config.repetitions {
            openWays()
        } else {
            if config.kind == .counter { progress.count += 1 } else { progress.markedDone = true }
            onUse(action)
        }
        Haptics.selection()
    }
}

/// One way a craving can end. A tinted card with an icon disc beside the words, so it reads as
/// recording the result rather than as navigation; both stay calm, neither looks like a warning.
private struct CravingOutcomeCard: View {
    let title: String
    let symbol: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: 32, height: 32)
                    .background(tint, in: Circle())
                    .accessibilityHidden(true)
                Text(title)
                    .font(.quitHeadline)
                    .foregroundColor(QuitTheme.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(tint.opacity(0.28), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(tint, lineWidth: 1.5))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .accessibilityLabel(title)
    }
}

struct ActionFooter: View {
    var title: String
    var detail: String? = nil
    var symbol: String = "arrow.right"
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.quitDisplay).fixedSize(horizontal: false, vertical: true)
                    if let detail { Text(detail).font(.system(size: 20, weight: .semibold, design: .rounded)).monospacedDigit().foregroundColor(QuitTheme.muted).accessibilityIdentifier("craving-action-timer") }
                }
                Spacer(minLength: 0)
                Image(systemName: symbol).font(.system(size: 24, weight: .semibold))
                    .frame(width: 64, height: 64).background(QuitTheme.paper.opacity(0.65), in: Circle())
            }
            .padding(.horizontal, 32).padding(.top, 40).padding(.bottom, 26)
            .frame(maxWidth: 600).frame(maxWidth: .infinity)
            .foregroundColor(QuitTheme.ink).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background { CravingActionSurface().fill(QuitTheme.peach).ignoresSafeArea(.container, edges: .bottom) }
    }
}

private struct CravingActionIllustration: View {
    var category: ReplacementActivityCategory
    var kind: CravingActionKind
    var done: Bool

    var body: some View {
        ZStack {
            if done {
                Image(systemName: "checkmark").font(.system(size: 70, weight: .light)).foregroundColor(QuitTheme.sage)
            } else if category == .movement {
                RoundedRectangle(cornerRadius: 55, style: .continuous).fill(QuitTheme.peach.opacity(0.5)).frame(width: 142, height: 192)
                RoundedRectangle(cornerRadius: 44, style: .continuous).stroke(QuitTheme.muted.opacity(0.6), lineWidth: 3).frame(width: 110, height: 172)
                Path { path in
                    path.move(to: CGPoint(x: 80, y: 182)); path.addLine(to: CGPoint(x: 80, y: 51)); path.addLine(to: CGPoint(x: 135, y: 25)); path.addLine(to: CGPoint(x: 135, y: 203)); path.closeSubpath()
                }.fill(QuitTheme.sage.opacity(0.6)).frame(width: 210, height: 224)
            } else if category == .sensory && kind == .timer {
                ZStack(alignment: .bottom) {
                    GlassOutline().fill(QuitTheme.paper)
                    Rectangle().fill(QuitTheme.sage.opacity(0.55)).frame(height: 104).frame(maxHeight: .infinity, alignment: .bottom).clipShape(GlassOutline())
                    GlassOutline().stroke(QuitTheme.muted.opacity(0.5), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                    Ellipse().stroke(QuitTheme.muted.opacity(0.35), lineWidth: 2).frame(height: 18).offset(y: -158)
                }.frame(width: 114, height: 176).rotationEffect(.degrees(-5))
            } else if category == .distraction && kind == .completion {
                Circle().fill(QuitTheme.peach.opacity(0.7)).frame(width: 146, height: 146)
                Circle().stroke(QuitTheme.muted.opacity(0.4), lineWidth: 2).frame(width: 122, height: 122)
                Image(systemName: "leaf").font(.system(size: 48, weight: .light)).foregroundColor(QuitTheme.muted).rotationEffect(.degrees(-20))
            } else {
                Image(systemName: kind.symbol).font(.system(size: 86, weight: .ultraLight)).foregroundColor(QuitTheme.sage)
            }
        }
    }
}

private struct GlassOutline: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: rect.width, y: 0))
            path.addLine(to: CGPoint(x: rect.width * 0.86, y: rect.height))
            path.addLine(to: CGPoint(x: rect.width * 0.14, y: rect.height))
            path.closeSubpath()
        }
    }
}

struct CravingActionsManagerView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @State private var removed: ReplacementActivity?
    @State private var removedPosition = 0
    /// The row whose editor is open, or `newActionID` while adding one.
    @State private var expanded: UUID?
    @State private var newActionID = UUID()
    /// The action being held and dragged to a new place.
    @State private var dragging: UUID?

    // Same rows as My triggers and My reasons; tapping one opens its editor right under it.
    var body: some View {
        RootScreen {
            ScrollViewReader { proxy in
                VStack(alignment: .leading, spacing: Spacing.smd) {
                    if store.replacementActivities.isEmpty && expanded != newActionID {
                        Text("Make room for what works for you. Add your first action below.")
                            .font(.quitBody).foregroundColor(QuitTheme.muted)
                    }
                    ForEach(Array(store.replacementActivities.enumerated()), id: \.element.id) { index, action in
                        row(action, index: index, proxy: proxy).id(action.id)
                            // hold to lift, then drag over other rows to reorder; each crossing saves the new order
                            .reorderable(action.id, dragging: $dragging, order: { store.replacementActivities.map(\.id) }) { id, offset in
                                store.moveReplacementActivity(id, direction: offset)
                            }
                        if expanded == action.id {
                            CravingActionEditorView(action: action, position: index)
                            .id("editor-\(action.id)")
                            .transition(.reveal)
                        }
                    }
                    if expanded == newActionID {
                        // stands in for the new action's row until it has a name; tapping it closes and keeps it
                        Button { open(nil, proxy: proxy) } label: {
                            HStack(spacing: Spacing.smd) {
                                Image(systemName: "plus")
                                    .font(.system(size: IconSize.discGlyph, weight: .bold))
                                    .foregroundColor(QuitTheme.cocoa)
                                    .frame(width: IconSize.disc, height: IconSize.disc)
                                    .background(QuitTheme.peachSoft, in: Circle())
                                Text("New action").font(.quitHeadline).foregroundColor(QuitTheme.ink)
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(QuitTheme.faint)
                                    .rotationEffect(.degrees(90))
                            }
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(QuietRowButtonStyle())
                        .overlay(alignment: .bottom) { QuitTheme.line.frame(height: 1) }
                        .accessibilityIdentifier("action-new-close")
                        .transition(.reveal)
                        CravingActionEditorView(action: ReplacementActivity(title: "", instruction: "", category: .distraction, durationSeconds: 60,
                            cravingConfiguration: CravingActionConfiguration()), position: store.replacementActivities.count, isNew: true)
                            .id("editor-\(newActionID)")
                            .transition(.reveal)
                    } else {
                        Button("Add action") { open(newActionID, proxy: proxy) }
                            .buttonStyle(PrimaryActionButtonStyle(symbol: "plus"))
                            .padding(.top, 2)
                            .accessibilityIdentifier("action-add")
                    }
                    if store.lastSaveStatus.isFailure {
                        StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
                    }
                }
                .onDrop(of: [UTType.text], isTargeted: nil) { _ in dragging = nil; return true }
            }
        }
        // a removed action can be brought back for 5 seconds
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let removed {
                UndoToast(message: "\(removed.title) removed") {
                    if store.saveCravingAction(removed, at: removedPosition) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 1)) { self.removed = nil }
                    }
                } expire: {
                    withAnimation(.easeInOut(duration: 0.3)) { self.removed = nil }
                }
                .id(removed.id)
            }
        }
        .multilineTextAlignment(.leading)
        .foregroundColor(QuitTheme.ink)
        .navigationTitle("Your actions").navigationBarTitleDisplayMode(.inline)
    }

    private func open(_ id: UUID?, proxy: ScrollViewProxy) {
        Haptics.selection()
        if id == nil { newActionID = UUID() }  // a fresh draft next time
        // one motion: the panel unrolls under its row while the list settles the row at the top
        let motion = Animation.spring(response: 0.42, dampingFraction: 1)
        withAnimation(motion) { expanded = id }
        guard let id else { return }
        // a beat later, once the list is tall enough for the scroll to move; it overlaps the unroll
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(motion) {
                if id == newActionID { proxy.scrollTo("editor-\(id)", anchor: .bottom) } else { proxy.scrollTo(id, anchor: .top) }
            }
        }
    }

    private func row(_ action: ReplacementActivity, index: Int, proxy: ScrollViewProxy) -> some View {
        let isOpen = expanded == action.id
        // The whole row is one button, so its pressed tint fills edge to edge; the On/Off switch sits on top of it.
        return Button { open(isOpen ? nil : action.id, proxy: proxy) } label: {
            HStack(spacing: Spacing.smd) {
                Image(systemName: action.symbol)
                    .font(.system(size: IconSize.discGlyph, weight: .bold))
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: IconSize.disc, height: IconSize.disc)
                    .background(QuitTheme.peachSoft, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(action.title).font(.quitHeadline).foregroundColor(QuitTheme.ink)
                    Text(action.actionSummary).font(.quitSubhead).foregroundColor(QuitTheme.muted)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Color.clear.frame(width: 52, height: 1)  // room for the switch or trash on top
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(QuitTheme.faint)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(QuietRowButtonStyle())
        .accessibilityValue(isOpen ? "Editing" : "")
        .accessibilityIdentifier("action-edit-\(action.title)")
        .overlay(alignment: .trailing) {
            Group {
                // an open row trades its switch for removal, which applies right away
                if isOpen {
                    RowIcon("trash", label: "Remove action") {
                        store.deleteReplacementActivity(action.id)
                        if !store.lastSaveStatus.isFailure {
                            withAnimation(.spring(response: 0.35, dampingFraction: 1)) { removed = action }
                            removedPosition = index
                            open(nil, proxy: proxy)
                        }
                    }
                    .accessibilityIdentifier("action-remove")
                } else {
                    OnOffBadge(isOn: action.isEnabled, label: "Show \(action.title)") {
                        store.setReplacementActivityEnabled(action.id, isEnabled: !action.isEnabled)
                    }
                    .accessibilityIdentifier("action-toggle-\(action.title)")
                }
            }
            .padding(.trailing, 12 + Spacing.smd)
        }
        .opacity(action.isEnabled ? 1 : 0.62)
        .overlay(alignment: .bottom) { QuitTheme.line.frame(height: 1) }
    }
}

/// A 44pt icon button that sits on a list row, like the trash on an open row.
struct RowIcon: View {
    let symbol: String
    let label: String
    let action: () -> Void

    init(_ symbol: String, label: String, action: @escaping () -> Void) {
        self.symbol = symbol
        self.label = label
        self.action = action
    }

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(QuitTheme.cocoa)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .accessibilityLabel(label)
    }
}

/// The On/Off switch on a closed list row.
struct OnOffBadge: View {
    let isOn: Bool
    let label: String
    let toggle: () -> Void

    var body: some View {
        Button {
            toggle()
            Haptics.selection()
        } label: {
            Text(isOn ? "On" : "Off")
                .font(.quitCaption)
                .foregroundColor(isOn ? QuitTheme.cocoa : QuitTheme.muted)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background((isOn ? QuitTheme.sage : QuitTheme.peach).opacity(0.42))
                .cornerRadius(Radius.small)
                .frame(minWidth: 52, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .accessibilityLabel(label).accessibilityValue(isOn ? "On" : "Off")
    }
}

/// "‹name› removed · Undo" pinned under a list; it leaves by itself after 5 seconds.
struct UndoToast: View {
    let message: String
    let undo: () -> Void
    let expire: () -> Void

    var body: some View {
        HStack(spacing: Spacing.smd) {
            Text(message)
                .font(.quitSubheadBold)
                .foregroundColor(QuitTheme.onCocoa)
                .lineLimit(1)
            Spacer(minLength: Spacing.sm)
            Button {
                Haptics.selection()
                undo()
            } label: {
                Text("Undo")
                    .font(.quitHeadline)
                    .foregroundColor(QuitTheme.peach)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
        .padding(.leading, Spacing.lg)
        .padding(.trailing, Spacing.smd)
        .padding(.vertical, Spacing.xs)
        .background(QuitTheme.cocoa, in: Capsule())
        .padding(.horizontal, Spacing.md)
        .padding(.bottom, Spacing.sm)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled else { return }
            expire()
        }
    }
}

extension ReplacementActivity {
    /// Icons offered in the action editor.
    static let symbolChoices = [
        "wind", "figure.walk", "drop.fill", "cup.and.saucer.fill", "eye.fill", "hand.raised.fill",
        "leaf.fill", "sun.max.fill", "moon.stars.fill", "music.note", "book.fill", "pencil",
        "heart.fill", "phone.fill", "gamecontroller.fill", "bicycle", "brain.head.profile", "pawprint.fill"
    ]

    /// The picked icon, else one suggested by the action's name, else its category's.
    var symbol: String {
        if let picked = cravingConfiguration?.symbol { return picked }
        let name = title.lowercased()
        let hints: [(String, String)] = [
            ("breath", "wind"), ("walk", "figure.walk"), ("water", "drop.fill"), ("sip", "cup.and.saucer.fill"),
            ("tea", "cup.and.saucer.fill"), ("look", "eye.fill"), ("hand", "hand.raised.fill"), ("scene", "leaf.fill"),
            ("music", "music.note"), ("song", "music.note"), ("read", "book.fill"), ("write", "pencil"),
            ("call", "phone.fill"), ("text", "phone.fill"), ("game", "gamecontroller.fill")
        ]
        return hints.first { name.contains($0.0) }?.1 ?? category.systemImage
    }
}

extension View {
    /// Hold to lift the row, then drag it over other rows; each crossing moves it there right away.
    func reorderable(_ id: UUID, dragging: Binding<UUID?>, order: @escaping () -> [UUID], move: @escaping (UUID, Int) -> Void) -> some View {
        opacity(dragging.wrappedValue == id ? 0.35 : 1)
            .onDrag {
                dragging.wrappedValue = id
                Haptics.selection()
                let provider = DragSessionProvider(object: id.uuidString as NSString)
                provider.onEnd = { dragging.wrappedValue = nil }
                return provider
            }
            .onDrop(of: [UTType.text], delegate: ReorderDrop(target: id, dragging: dragging, order: order, move: move))
    }
}

/// The drag session holds its item provider until the drag ends, dropped or cancelled, so its release marks the end.
private final class DragSessionProvider: NSItemProvider {
    var onEnd: (() -> Void)?
    deinit {
        let onEnd = onEnd
        DispatchQueue.main.async { onEnd?() }
    }
}

/// Moves the held row into the slot of whichever row it's dragged over.
private struct ReorderDrop: DropDelegate {
    let target: UUID
    @Binding var dragging: UUID?
    let order: () -> [UUID]
    let move: (UUID, Int) -> Void

    func dropEntered(info: DropInfo) {
        let ids = order()
        guard let dragging, dragging != target,
              let from = ids.firstIndex(of: dragging),
              let to = ids.firstIndex(of: target) else { return }
        Haptics.selection()
        withAnimation(.spring(response: 0.3, dampingFraction: 1)) { move(dragging, to - from) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}

/// Unrolls a view from its top edge, so a panel grows downward instead of sliding over what's above it.
struct RevealFromTop: ViewModifier, Animatable {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content
            .mask(alignment: .top) {
                GeometryReader { geometry in
                    Rectangle().frame(height: geometry.size.height * progress)
                }
            }
            .opacity(Double(min(1, progress * 2)))
    }
}

extension AnyTransition {
    static var reveal: AnyTransition {
        .modifier(active: RevealFromTop(progress: 0), identity: RevealFromTop(progress: 1))
    }
}

struct CravingActionEditorView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @State private var draft: ReplacementActivity
    @State private var config: CravingActionConfiguration
    private let original: ReplacementActivity
    var isNew: Bool
    /// Where the action sits now; dragging the row changes it right away.
    private let position: Int

    init(action: ReplacementActivity, position: Int, isNew: Bool = false) {
        original = action
        _draft = State(initialValue: action)
        _config = State(initialValue: action.actionConfiguration)
        self.position = position
        self.isNew = isNew
    }

    private var changed: Bool { draft != original || config != original.actionConfiguration }

    // Opens under its row in Your actions, so editing never leaves the list.
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
                field("Name") {
                    TextField("Name your action", text: $draft.title)
                        .textFieldStyle(QuietFieldStyle())
                        .accessibilityIdentifier("action-name")
                }
                field("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.sm), count: 6), spacing: Spacing.sm) {
                        ForEach(ReplacementActivity.symbolChoices, id: \.self) { symbol in
                            let selected = (config.symbol ?? draft.symbol) == symbol
                            Button {
                                Haptics.selection()
                                config.symbol = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(selected ? QuitTheme.onCocoa : QuitTheme.cocoa)
                                    .frame(width: 44, height: 44)
                                    .background(selected ? QuitTheme.cocoa : QuitTheme.peachSoft, in: Circle())
                            }
                            .buttonStyle(PressFeedbackButtonStyle())
                            .accessibilityLabel(symbol.replacingOccurrences(of: ".fill", with: "").replacingOccurrences(of: ".", with: " "))
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                }
                field("Instructions (optional)") {
                    TextEditor(text: $draft.instruction).scrollContentBackgroundHiddenIfAvailable()
                        .font(.quitInput).tint(QuitTheme.cocoa)
                        .frame(minHeight: 80)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(QuitFieldSurface())
                        .accessibilityIdentifier("action-instructions")
                }
                field("How it works") {
                    HStack {
                        Picker("How it works", selection: $config.kind) {
                            ForEach(CravingActionKind.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.menu).accessibilityIdentifier("action-kind")
                        Spacer(minLength: 0)
                    }
                    .font(.quitInput)
                    .padding(.horizontal, 4)
                    .frame(minHeight: 48)
                    .background(QuitFieldSurface())
                }
                if config.kind.isTimed {
                    Stepper(value: $draft.durationSeconds, in: 30...1800, step: 30) {
                        Text("\(Double(draft.durationSeconds) / 60, specifier: "%g") \(draft.durationSeconds == 60 ? "minute" : "minutes")")
                    }
                    .font(.quitSubheadBold)
                } else if config.kind == .counter {
                    Stepper("\(config.repetitions) repetitions", value: $config.repetitions, in: 1...50).font(.quitSubheadBold)
                }
                field("Button label") {
                    TextField("Button label", text: $config.buttonTitle)
                        .textFieldStyle(QuietFieldStyle())
                        .accessibilityIdentifier("action-button-label")
                }
                if store.lastSaveStatus.isFailure { StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError) }
        }
        .padding(Spacing.md)
        .background(QuitTheme.paper, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .multilineTextAlignment(.leading)
        .foregroundColor(QuitTheme.ink)
        // No save button: closing the panel keeps what was typed. A new action needs a name to be kept.
        .onDisappear {
            // a removed action stays removed, even if it had unsaved edits
            let stillListed = store.replacementActivities.contains { $0.id == draft.id }
            guard isNew ? !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty : (changed && stillListed) else { return }
            draft.cravingConfiguration = config
            _ = store.saveCravingAction(draft, at: position)
        }
        .onChange(of: config.kind) { kind in
            config.buttonTitle = kind.isTimed ? "Let's begin" : kind == .counter ? "Found one" : "I've done it"
            config.headline = nil
        }
    }

    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(label).font(.quitSubheadBold).foregroundColor(QuitTheme.muted)
            content()
        }
    }
}
