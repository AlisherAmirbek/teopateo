import SwiftUI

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

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                if store.replacementActivities.isEmpty {
                    Text("Make room for what works for you. Add your first action below.")
                        .font(.quitBody).foregroundColor(QuitTheme.muted).padding(.vertical, 40)
                }
                ForEach(Array(store.replacementActivities.enumerated()), id: \.element.id) { index, action in
                    HStack(spacing: 12) {
                        Button {
                            store.setReplacementActivityEnabled(action.id, isEnabled: !action.isEnabled)
                            Haptics.selection()
                        } label: {
                            Image(systemName: action.isEnabled ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 24)).foregroundColor(action.isEnabled ? QuitTheme.muted : QuitTheme.faint).frame(width: 44, height: 52)
                        }
                        .accessibilityLabel("Show \(action.title)").accessibilityValue(action.isEnabled ? "On" : "Off")
                        .accessibilityIdentifier("action-toggle-\(action.title)")
                        NavigationLink {
                            CravingActionEditorView(action: action, position: index) { deleted in
                                removed = deleted; removedPosition = index
                            }
                        } label: {
                            HStack(spacing: 16) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(action.title).font(.quitLabel)
                                    Text(action.actionSummary).font(.quitCaptionRegular).foregroundColor(QuitTheme.muted)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "pencil").font(.system(size: 20)).frame(width: 44, height: 44)
                            }.opacity(action.isEnabled ? 1 : 0.5).contentShape(Rectangle())
                        }.accessibilityIdentifier("action-edit-\(action.title)")
                    }.padding(.vertical, 8)
                }
                if let removed {
                    HStack {
                        Text("Action removed.").font(.quitSubhead)
                        Spacer()
                        Button("Undo") {
                            if store.saveCravingAction(removed, at: removedPosition) { self.removed = nil }
                        }.frame(minHeight: 44)
                    }.padding(.top, 16)
                }
                if store.lastSaveStatus.isFailure {
                    StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
                }
            }.padding(20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            NavigationLink {
                CravingActionEditorView(action: ReplacementActivity(title: "", instruction: "", category: .distraction, durationSeconds: 60,
                    cravingConfiguration: CravingActionConfiguration()), position: store.replacementActivities.count, isNew: true)
            } label: {
                HStack {
                    Text("Add an action").font(.quitTitle)
                    Spacer()
                    Image(systemName: "plus").font(.system(size: 20)).frame(width: 52, height: 52).background(QuitTheme.paper.opacity(0.65), in: Circle())
                }.padding(.horizontal, 32).padding(.top, 32).padding(.bottom, 20)
            }
            .accessibilityIdentifier("action-add")
            .background { CravingActionSurface().fill(QuitTheme.peach).ignoresSafeArea(.container, edges: .bottom) }
        }
        .multilineTextAlignment(.leading)
        .foregroundColor(QuitTheme.ink).background(QuitTheme.background.ignoresSafeArea())
        .navigationTitle("Your actions").navigationBarTitleDisplayMode(.inline)
    }
}

struct CravingActionEditorView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ReplacementActivity
    @State private var config: CravingActionConfiguration
    @State private var position: Int
    @State private var discardChanges = false
    private let original: ReplacementActivity
    private let originalPosition: Int
    var isNew: Bool
    var onRemove: (ReplacementActivity) -> Void

    init(action: ReplacementActivity, position: Int, isNew: Bool = false, onRemove: @escaping (ReplacementActivity) -> Void = { _ in }) {
        original = action; originalPosition = position
        _draft = State(initialValue: action)
        _config = State(initialValue: action.actionConfiguration)
        _position = State(initialValue: position)
        self.isNew = isNew; self.onRemove = onRemove
    }

    private var changed: Bool { draft != original || config != original.actionConfiguration || position != originalPosition }
    private var count: Int { store.replacementActivities.count + (isNew ? 1 : 0) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                field("Name") { TextField("Name your action", text: $draft.title).accessibilityIdentifier("action-name") }
                field("Instructions (optional)") {
                    TextEditor(text: $draft.instruction).scrollContentBackgroundHiddenIfAvailable()
                        .frame(minHeight: 80).accessibilityIdentifier("action-instructions")
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("How it works").font(.quitCaption).foregroundColor(QuitTheme.muted)
                    Picker("How it works", selection: $config.kind) {
                        ForEach(CravingActionKind.allCases, id: \.self) { Text($0.title).tag($0) }
                    }.pickerStyle(.menu).font(.quitBody).frame(minHeight: 44).accessibilityIdentifier("action-kind")
                }
                if config.kind.isTimed {
                    Stepper(value: $draft.durationSeconds, in: 30...1800, step: 30) {
                        Text("\(Double(draft.durationSeconds) / 60, specifier: "%g") minutes").font(.quitBody)
                    }
                } else if config.kind == .counter {
                    Stepper("\(config.repetitions) repetitions", value: $config.repetitions, in: 1...50).font(.quitBody)
                }
                field("Button label") { TextField("Button label", text: $config.buttonTitle).accessibilityIdentifier("action-button-label") }
                HStack {
                    Button { position = max(0, position - 1) } label: { Label("Move earlier", systemImage: "arrow.up") }.disabled(position == 0)
                    Spacer()
                    Button { position = min(count - 1, position + 1) } label: { Label("Move later", systemImage: "arrow.down") }.disabled(position >= count - 1)
                }.font(.quitSubhead).frame(minHeight: 44)
                Text("Position \(position + 1) of \(count)").font(.quitCaptionRegular).foregroundColor(QuitTheme.muted)
                if !isNew {
                    Button("Remove action", role: .destructive) {
                        store.deleteReplacementActivity(original.id)
                        if !store.lastSaveStatus.isFailure { onRemove(original); dismiss() }
                    }.font(.quitBody).frame(minHeight: 44).accessibilityIdentifier("action-remove")
                }
                if store.lastSaveStatus.isFailure { StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError) }
            }.padding(24).frame(maxWidth: 600).frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ActionFooter(title: "Save action", symbol: "checkmark") {
                draft.cravingConfiguration = config
                if store.saveCravingAction(draft, at: position) { dismiss() }
            }.accessibilityIdentifier("action-save")
        }
        .multilineTextAlignment(.leading)
        .foregroundColor(QuitTheme.ink).background(QuitTheme.background.ignoresSafeArea())
        .navigationTitle(isNew ? "New action" : "Edit action").navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar { ToolbarItem(placement: .navigationBarLeading) { Button("Cancel") { if changed { discardChanges = true } else { dismiss() } } } }
        .interactiveDismissDisabled(changed)
        .confirmationDialog("Discard your changes?", isPresented: $discardChanges, titleVisibility: .visible) {
            Button("Discard changes", role: .destructive) { dismiss() }
            Button("Keep editing", role: .cancel) { }
        }
        .onChange(of: config.kind) { kind in
            config.buttonTitle = kind.isTimed ? "Let's begin" : kind == .counter ? "Found one" : "I've done it"
            config.headline = nil
        }
    }

    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.quitCaption).foregroundColor(QuitTheme.muted)
            content().font(.quitBody).padding(12).background(QuitTheme.paper, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}
