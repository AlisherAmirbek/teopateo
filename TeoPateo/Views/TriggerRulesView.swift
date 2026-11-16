import SwiftUI
import UniformTypeIdentifiers

/// My triggers, managed in place like Your actions: tap a rule to edit it under its row, hold to reorder.
struct TriggerRulesManagerView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @State private var expanded: UUID?
    @State private var newRuleID = UUID()
    @State private var dragging: UUID?
    @State private var removed: TriggerRule?
    @State private var removedPosition = 0
    /// The rule to open on arrival (the Plan card's pencil), or `startsNew` to begin adding one.
    private let opening: UUID?
    private let startsNew: Bool

    init(opening: UUID? = nil, startsNew: Bool = false) {
        self.opening = opening
        self.startsNew = startsNew
    }

    var body: some View {
        RootScreen {
            ScrollViewReader { proxy in
                VStack(alignment: .leading, spacing: Spacing.smd) {
                    if store.triggerRules.isEmpty && expanded != newRuleID {
                        Text("Name a moment that pulls you toward a cigarette, and what you'll do instead.")
                            .font(.quitBody).foregroundColor(QuitTheme.muted)
                    }
                    ForEach(Array(store.triggerRules.enumerated()), id: \.element.id) { index, rule in
                        row(rule, index: index, proxy: proxy).id(rule.id)
                            .reorderable(rule.id, dragging: $dragging, order: { store.triggerRules.map(\.id) }) { id, offset in
                                store.moveTriggerRule(id, direction: offset)
                            }
                        if expanded == rule.id {
                            TriggerRuleEditorView(rule: rule)
                                .id("editor-\(rule.id)")
                                .transition(.reveal)
                        }
                    }
                    if expanded == newRuleID {
                        // stands in for the new rule's row; tapping it closes the editor and keeps what's typed
                        Button { open(nil, proxy: proxy) } label: {
                            HStack(spacing: Spacing.smd) {
                                disc("plus")
                                Text("New trigger").font(.quitHeadline).foregroundColor(QuitTheme.ink)
                                Spacer(minLength: 8)
                                chevron(open: true)
                            }
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(QuietRowButtonStyle())
                        .overlay(alignment: .bottom) { QuitTheme.line.frame(height: 1) }
                        .accessibilityIdentifier("trigger-new-close")
                        .transition(.reveal)
                        TriggerRuleEditorView(rule: TriggerRule(trigger: "", action: ""), isNew: true)
                            .id("editor-\(newRuleID)")
                            .transition(.reveal)
                    } else {
                        Button("Add trigger") { open(newRuleID, proxy: proxy) }
                            .buttonStyle(PrimaryActionButtonStyle(symbol: "plus"))
                            .padding(.top, 2)
                            .accessibilityIdentifier("plan-add-trigger-rule-button")
                    }
                    if store.lastSaveStatus.isFailure {
                        StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
                    }
                }
                .onDrop(of: [.text], isTargeted: nil) { _ in dragging = nil; return true }
                .onAppear {
                    guard expanded == nil else { return }
                    if startsNew { open(newRuleID, proxy: proxy) } else if let opening { open(opening, proxy: proxy) }
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let removed {
                UndoToast(message: "\(removed.trigger) removed") {
                    store.restoreTriggerRule(removed, at: removedPosition)
                    withAnimation(.spring(response: 0.35, dampingFraction: 1)) { self.removed = nil }
                } expire: {
                    withAnimation(.easeInOut(duration: 0.3)) { self.removed = nil }
                }
                .id(removed.id)
            }
        }
        .multilineTextAlignment(.leading)
        .foregroundColor(QuitTheme.ink)
        .navigationTitle("My triggers").navigationBarTitleDisplayMode(.inline)
    }

    private func open(_ id: UUID?, proxy: ScrollViewProxy) {
        Haptics.selection()
        if id == nil { newRuleID = UUID() }
        let motion = Animation.spring(response: 0.42, dampingFraction: 1)
        withAnimation(motion) { expanded = id }
        guard let id else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(motion) {
                if id == newRuleID { proxy.scrollTo("editor-\(id)", anchor: .bottom) } else { proxy.scrollTo(id, anchor: .top) }
            }
        }
    }

    private func row(_ rule: TriggerRule, index: Int, proxy: ScrollViewProxy) -> some View {
        let isOpen = expanded == rule.id
        return Button { open(isOpen ? nil : rule.id, proxy: proxy) } label: {
            HStack(spacing: Spacing.smd) {
                disc("bolt.fill")
                VStack(alignment: .leading, spacing: 2) {
                    Text(rule.trigger).font(.quitHeadline).foregroundColor(QuitTheme.ink)
                    Text(rule.action).font(.quitSubhead).foregroundColor(QuitTheme.muted)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Color.clear.frame(width: 52, height: 1)  // room for the switch or trash on top
                chevron(open: isOpen)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(QuietRowButtonStyle())
        .accessibilityValue(isOpen ? "Editing" : "")
        .accessibilityIdentifier("trigger-edit-\(rule.trigger)")
        .overlay(alignment: .trailing) {
            Group {
                if isOpen {
                    RowIcon("trash", label: "Remove trigger") {
                        store.deleteTriggerRule(rule.id)
                        guard !store.lastSaveStatus.isFailure else { return }
                        withAnimation(.spring(response: 0.35, dampingFraction: 1)) { removed = rule }
                        removedPosition = index
                        open(nil, proxy: proxy)
                    }
                    .accessibilityIdentifier("trigger-remove")
                } else {
                    OnOffBadge(isOn: rule.isEnabled, label: "Use \(rule.trigger)") {
                        store.setTriggerRuleEnabled(rule.id, isEnabled: !rule.isEnabled)
                    }
                    .accessibilityIdentifier("trigger-toggle-\(rule.trigger)")
                }
            }
            .padding(.trailing, 12 + Spacing.smd)
        }
        .opacity(rule.isEnabled ? 1 : 0.62)
        .overlay(alignment: .bottom) { QuitTheme.line.frame(height: 1) }
    }

    private func disc(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: IconSize.discGlyph, weight: .bold))
            .foregroundColor(QuitTheme.cocoa)
            .frame(width: IconSize.disc, height: IconSize.disc)
            .background(QuitTheme.peachSoft, in: Circle())
    }

    private func chevron(open: Bool) -> some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(QuitTheme.faint)
            .rotationEffect(.degrees(open ? 90 : 0))
            .accessibilityHidden(true)
    }
}

/// The When / I'll card under an open trigger row. Closing it keeps the edit; a new rule needs both lines.
struct TriggerRuleEditorView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @State private var trigger: String
    @State private var action: String
    private let rule: TriggerRule
    private let isNew: Bool

    init(rule: TriggerRule, isNew: Bool = false) {
        self.rule = rule
        self.isNew = isNew
        _trigger = State(initialValue: rule.trigger)
        _action = State(initialValue: rule.action)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            field("When") {
                TextField("After coffee", text: $trigger)
                    .textFieldStyle(QuietFieldStyle())
                    .accessibilityIdentifier("plan-trigger-field")
            }
            field("I'll") {
                TextField("Drink cold water first", text: $action)
                    .textFieldStyle(QuietFieldStyle())
                    .accessibilityIdentifier("plan-action-field")
            }
        }
        .padding(Spacing.md)
        .background(QuitTheme.paper, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .onDisappear(perform: save)
    }

    private func save() {
        let filled = !trigger.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !action.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard filled else { return }  // an emptied line keeps the rule as it was
        if isNew {
            store.addTriggerRule(trigger: trigger, action: action)
        } else if let current = store.triggerRules.first(where: { $0.id == rule.id }),  // a removed rule stays removed
                  trigger != current.trigger || action != current.action {
            store.updateTriggerRule(id: rule.id, trigger: trigger, action: action, isEnabled: current.isEnabled)
        }
    }

    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(label).font(.quitSubheadBold).foregroundColor(QuitTheme.muted)
            content()
        }
    }
}
