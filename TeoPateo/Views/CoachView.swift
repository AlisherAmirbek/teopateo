import Foundation
import SwiftUI

struct CoachView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var store: TeoPateoStore
    @EnvironmentObject private var subscriptionStore: SubscriptionStore
    @State private var input = ""
    @State private var chatPendingDeletion: CoachChat?
    @State private var pendingConsent: PendingCoachConsent?
    @State private var followsLatest = true
    @State private var contentFrame = CGRect.zero
    @State private var scrollRequest = 0
    @GestureState private var isDraggingConversation = false
    @FocusState private var inputIsFocused: Bool

    private let bottomAnchor = "coach-conversation-bottom"
    private let promptOptions = [
        CoachPromptOption(
            title: "I want to smoke now",
            symbol: "wind",
            message: "I want to smoke now. Help me get through the next 10 minutes."
        ),
        CoachPromptOption(
            title: "I already smoked",
            symbol: "heart",
            message: "I smoked and want help getting back on track without spiraling."
        ),
        CoachPromptOption(
            title: "Plan a risky moment",
            symbol: "clock",
            message: "Help me plan for a risky smoking moment."
        )
    ]

    var body: some View {
        if subscriptionStore.hasAccess(to: .aiCoach) {
            premiumCoach
        } else {
            lockedCoach
        }
    }

    private var lockedCoach: some View {
        RootScreen {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                Text("Coach · AI quit support")
                    .font(.quitLabel)
                    .foregroundColor(QuitTheme.muted)
                emptyChat

                VStack(alignment: .leading, spacing: Spacing.md) {
                    Label("Your coach, with Premium", systemImage: "lock")
                        .font(.quitSection)
                    Text("Talk through cravings, slips, and your next step with Teo.")
                        .font(.quitBody)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("See Premium support") {
                        subscriptionStore.presentPaywall(for: .aiCoach)
                    }
                    .buttonStyle(PrimaryActionButtonStyle())
                    .accessibilityIdentifier("unlock-aiCoach-button")
                }
                .foregroundColor(QuitTheme.ink)
                .padding(Spacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(QuitTheme.peachSoft, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))

                Button {
                    store.isFreeRescueFallbackPresented = true
                } label: {
                    HStack(spacing: Spacing.smd) {
                        Image(systemName: "wind")
                            .frame(width: 44, height: 44)
                            .background(QuitTheme.paper, in: Circle())
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text("Need a moment right now?").font(.quitSubheadBold)
                            Text("Open a free craving reset").font(.quitSubhead).foregroundColor(QuitTheme.muted)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.right")
                    }
                    .foregroundColor(QuitTheme.ink)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(QuietRowButtonStyle())
                .accessibilityIdentifier("free-aiCoach-craving-reset-button")
            }
        }
    }

    private var premiumCoach: some View {
        GeometryReader { geometry in
            let metrics = AdaptiveScreenMetrics(
                width: geometry.size.width,
                horizontalSizeClass: horizontalSizeClass,
                dynamicTypeSize: dynamicTypeSize
            )

            ScrollViewReader { scroll in
                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, metrics.horizontalPadding)
                        .padding(.vertical, Spacing.sm)
                    GeometryReader { viewport in
                        let visibleBottom = viewport.size.height - viewport.safeAreaInsets.bottom
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: Spacing.lg) {
                                if shouldShowPromptStarters {
                                    emptyChat
                                    prompts
                                } else {
                                    messages
                                }
                                responseStatus
                                Color.clear.frame(height: 1).id(bottomAnchor)
                            }
                            .padding(.horizontal, metrics.horizontalPadding)
                            .padding(.vertical, Spacing.lg)
                            .frame(width: min(geometry.size.width, metrics.readingMaxWidth))
                            .frame(maxWidth: .infinity)
                            .background(GeometryReader { content in
                                Color.clear.preference(
                                    key: CoachContentFrameKey.self,
                                    value: content.frame(in: .named("coach-conversation"))
                                )
                            })
                        }
                        .modifier(CoachKeyboardDismissal())
                        .coordinateSpace(name: "coach-conversation")
                        .clipped()
                        .accessibilityIdentifier("coach-scroll-view")
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 4)
                                .updating($isDraggingConversation) { _, dragging, _ in
                                    dragging = true
                                }
                                .onChanged { drag in
                                    // Pause before the next layout pass, which may follow a keyboard dismissal.
                                    if drag.translation.height > 0, contentFrame.height > visibleBottom {
                                        followsLatest = false
                                    }
                                }
                        )
                        .onPreferenceChange(CoachContentFrameKey.self) { frame in
                            let resized = abs(frame.height - contentFrame.height) > 1
                            let movedTowardBottom = frame.minY < contentFrame.minY - 1
                            contentFrame = frame
                            let nearBottom = frame.maxY <= visibleBottom + 80
                            if isDraggingConversation && !nearBottom {
                                followsLatest = false
                            } else if !followsLatest && movedTowardBottom && nearBottom && !resized {
                                // Include deceleration after a drag, but not a viewport or content resize.
                                followsLatest = true
                            }
                            if resized { scrollToLatest(scroll) }
                        }
                        .onChange(of: visibleBottom) { _ in scrollToLatest(scroll) }
                    }
                }
                .frame(width: geometry.size.width)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(spacing: Spacing.sm) {
                        if !followsLatest && !store.coachMessages.isEmpty {
                            Button {
                                followsLatest = true
                                scrollToLatest(scroll, animated: true)
                            } label: {
                                Label("Latest reply", systemImage: "arrow.down")
                                    .font(.quitCaption)
                                    .padding(.horizontal, Spacing.md)
                                    .frame(minHeight: 44)
                                    .background(QuitTheme.peachSoft, in: Capsule())
                            }
                            .buttonStyle(PressFeedbackButtonStyle())
                            .accessibilityIdentifier("coach-latest-button")
                        }
                        inputRow
                    }
                    .padding(.horizontal, metrics.horizontalPadding)
                    .padding(.vertical, Spacing.sm)
                    .frame(maxWidth: metrics.readingMaxWidth)
                    .frame(maxWidth: .infinity)
                    .background(QuitTheme.background)
                }
                .onChange(of: scrollRequest) { _ in scrollToLatest(scroll) }
                .onChange(of: store.selectedCoachChatID) { _ in
                    followsLatest = true
                    contentFrame = .zero
                    scrollToLatest(scroll)
                }
                .onAppear { scrollToLatest(scroll) }
            }
            .background(QuitTheme.background.ignoresSafeArea())
        }
        .alert(item: $chatPendingDeletion) { chat in
            Alert(
                title: Text("Delete chat?"),
                message: Text("This removes this coach conversation."),
                primaryButton: .destructive(Text("Delete")) {
                    input = ""
                    store.deleteCoachChat(chat.id)
                },
                secondaryButton: .cancel()
            )
        }
        .sheet(item: $pendingConsent) { consent in
            CoachConsentSheet(
                messagePreview: consent.message,
                showsUnder18Notice: (store.userProfile?.age ?? 18) < 18,
                allow: {
                    let message = consent.message
                    guard store.grantCoachDataConsent() else { return }
                    if input.trimmingCharacters(in: .whitespacesAndNewlines) == message {
                        input = ""
                    }
                    pendingConsent = nil
                    followsLatest = true
                    scrollRequest += 1
                    Task {
                        await store.sendCoachMessage(message)
                    }
                },
                decline: {
                    store.declineCoachDataConsent()
                    pendingConsent = nil
                }
            )
        }
    }

    private var header: some View {
        HStack(spacing: Spacing.smd) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Coach")
                    .font(.quitSection)
                    .foregroundColor(QuitTheme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("AI quit support")
                    .font(.quitCaptionRegular)
                    .foregroundColor(QuitTheme.muted)
            }

            Spacer(minLength: Spacing.sm)

            HStack(spacing: Spacing.sm) {
                Menu {
                    ForEach(store.coachChats) { chat in
                        chatButton(chat)
                    }
                    Divider()
                    Button(role: .destructive) {
                        chatPendingDeletion = store.selectedCoachChat
                    } label: {
                        Label("Delete this conversation", systemImage: "trash")
                    }
                    .disabled(!store.canDeleteSelectedCoachChat)
                    .accessibilityIdentifier("coach-delete-chat-button")
                } label: {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: IconSize.buttonGlyph, weight: .semibold))
                        .foregroundColor(QuitTheme.ink)
                        .frame(width: IconSize.button, height: IconSize.button)
                        .background(QuitTheme.paper, in: Circle())
                }
                .accessibilityLabel("Conversations")
                .accessibilityIdentifier("coach-history-button")
                .disabled(store.isCoachResponding)

                Button {
                    input = ""
                    inputIsFocused = false
                    store.startNewCoachChat()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: IconSize.buttonGlyph, weight: .bold))
                        .foregroundColor(store.canStartNewCoachChat ? QuitTheme.ink : QuitTheme.muted)
                        .frame(width: IconSize.button, height: IconSize.button)
                        .background(store.canStartNewCoachChat ? QuitTheme.peachSoft : QuitTheme.paper, in: Circle())
                }
                .disabled(!store.canStartNewCoachChat)
                .buttonStyle(PressFeedbackButtonStyle())
                .accessibilityLabel("Start new coach chat")
                .accessibilityIdentifier("coach-new-chat-button")
            }
        }
    }

    @ViewBuilder
    private var messages: some View {
        ForEach(store.coachMessages) { message in
            if !message.text.isEmpty {
                CoachMessageBubble(message: message) { messageID in
                    store.reportUnsafeCoachMessage(messageID)
                }
            }
        }

        if store.isCoachResponding {
            HStack(spacing: Spacing.sm) {
                ProgressView()
                    .tint(QuitTheme.cocoa)
                Text("Teo is thinking…")
                    .font(.quitSubhead)
                    .foregroundColor(QuitTheme.muted)
            }
            .accessibilityIdentifier("coach-response-progress")
        }
    }

    private var emptyChat: some View {
        VStack(spacing: Spacing.smd) {
            TeoMascotView(expression: .resting)
                .frame(height: dynamicTypeSize.isAccessibilitySize ? 104 : 128)
                .accessibilityHidden(true)
            Text("Talk it through.")
                .font(.quitDisplay)
                .foregroundColor(QuitTheme.ink)
                .accessibilityAddTraits(.isHeader)
            Text("What's happening right now?")
                .font(.quitSubhead)
                .foregroundColor(QuitTheme.muted)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var responseStatus: some View {
        if let message = store.coachResponseState.message {
            Text(message)
                .font(.quitCaption)
                .foregroundColor(QuitTheme.cocoa)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(QuitTheme.peachSoft)
                .cornerRadius(Radius.control)
        }
    }

    private var prompts: some View {
        VStack(spacing: Spacing.smd) {
            promptButton(promptOptions[0], featured: true)
            ForEach(promptOptions.dropFirst()) { option in
                promptButton(option)
            }
        }
    }

    private var inputRow: some View {
        HStack(spacing: Spacing.smd) {
            TextField("Message to coach", text: $input, prompt: Text("Tell Teo what's going on…").foregroundColor(QuitTheme.muted))
                .font(.quitSubhead)
                .foregroundColor(QuitTheme.ink)
                .padding(.leading, Spacing.smd)
                .frame(minHeight: 44)
                .submitLabel(.send)
                .focused($inputIsFocused)
                .onSubmit(sendCurrentInput)
                .accessibilityLabel("Message to coach")
                .accessibilityIdentifier("coach-input-field")

            Button(action: sendCurrentInput) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(canSendInput ? QuitTheme.onCocoa : QuitTheme.muted)
                    .frame(width: 44, height: 44)
                    .background(canSendInput ? QuitTheme.cocoa : QuitTheme.background, in: Circle())
            }
            .disabled(!canSendInput)
            .buttonStyle(PressFeedbackButtonStyle())
            .accessibilityLabel("Send message")
            .accessibilityIdentifier("coach-send-button")
        }
        .padding(Spacing.sm)
        .background(QuitTheme.paper, in: Capsule())
        .overlay(Capsule().stroke(inputIsFocused ? QuitTheme.cocoa.opacity(0.5) : QuitTheme.line, lineWidth: 1))
    }

    private func promptButton(_ option: CoachPromptOption, featured: Bool = false) -> some View {
        Button {
            Haptics.selection()
            requestCoachSend(option.message)
        } label: {
            HStack(spacing: Spacing.smd) {
                if !featured {
                    Image(systemName: option.symbol)
                        .font(.quitHeadline)
                        .frame(width: 44, height: 44)
                        .background(option.symbol == "heart" ? QuitTheme.sage.opacity(0.28) : QuitTheme.paper, in: Circle())
                }
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    if featured {
                        Label("Right now", systemImage: option.symbol)
                            .font(.quitLabel)
                    }
                    Text(option.title)
                        .font(featured ? .quitTitle : .quitSubheadBold)
                    if featured {
                        Text("Let's get through this urge.")
                            .font(.quitSubhead)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Spacing.sm)
                Image(systemName: featured ? "arrow.right" : "chevron.right")
                    .font(featured ? .quitHeadline : .quitCaption)
                    .frame(width: featured ? 44 : 16, height: 44)
                    .background(featured ? QuitTheme.paper.opacity(0.72) : .clear, in: Circle())
                    .accessibilityHidden(true)
            }
            .foregroundColor(QuitTheme.ink)
            .padding(featured ? Spacing.lg : 0)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(featured ? QuitTheme.peachSoft : .clear, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .disabled(store.isCoachResponding)
        .opacity(store.isCoachResponding ? 0.55 : 1)
        .accessibilityLabel(option.title)
        .accessibilityIdentifier("coach-prompt-\(option.title)")
    }

    private func chatButton(_ chat: CoachChat) -> some View {
        let isSelected = store.selectedCoachChatID == chat.id

        return Button {
            input = ""
            inputIsFocused = false
            store.selectCoachChat(chat.id)
        } label: {
            if isSelected {
                Label(chat.displayTitle, systemImage: "checkmark")
            } else {
                Text(chat.displayTitle)
            }
        }
        .accessibilityLabel(chat.displayTitle)
        .accessibilityValue(L10n.selectedState(isSelected))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("coach-chat-\(chat.id.uuidString)")
    }

    private var canSendInput: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !store.isCoachResponding
    }

    private var shouldShowPromptStarters: Bool {
        !store.coachMessages.contains { $0.isUser }
    }

    private func scrollToLatest(_ scroll: ScrollViewProxy, animated: Bool = false) {
        guard followsLatest, !isDraggingConversation, !shouldShowPromptStarters else { return }
        withAnimation(animated && !reduceMotion ? .easeOut(duration: 0.2) : nil) {
            scroll.scrollTo(bottomAnchor, anchor: .bottom)
        }
    }

    private func sendCurrentInput() {
        let message = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty, !store.isCoachResponding else { return }
        requestCoachSend(message)
    }

    private func requestCoachSend(_ message: String) {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !store.isCoachResponding else { return }
        guard store.canSendCoachDataOffDevice else {
            pendingConsent = PendingCoachConsent(message: trimmed)
            return
        }

        if input.trimmingCharacters(in: .whitespacesAndNewlines) == trimmed {
            input = ""
        }
        followsLatest = true
        scrollRequest += 1
        Task {
            await store.sendCoachMessage(trimmed)
        }
    }
}

private struct CoachContentFrameKey: PreferenceKey {
    static var defaultValue = CGRect.zero

    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        value = nextValue()
    }
}

private struct PendingCoachConsent: Identifiable, Equatable {
    let id = UUID()
    let message: String
}

private struct CoachPromptOption: Identifiable {
    let title: String
    let symbol: String
    let message: String

    var id: String { title }
}

private struct CoachConsentSheet: View {
    @Environment(\.dismiss) private var dismiss

    let messagePreview: String
    let showsUnder18Notice: Bool
    let allow: () -> Void
    let decline: () -> Void

    var body: some View {
        ZStack {
            QuitTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    header
                    disclosure
                    messageContext
                    actions
                }
                .padding(24)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Coach sharing")
                .font(.quitCaption)
                .foregroundColor(QuitTheme.muted)
            Text("Allow AI coach replies?")
                .font(.quitDisplay)
                .foregroundColor(QuitTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var disclosure: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            disclosureRow(
                icon: "arrow.up.forward",
                title: "What leaves this device",
                detail: "Your coach message and a short quit-plan context: smoking history, check-ins, cravings, slips, triggers, reasons, and replacement activities."
            )
            disclosureRow(
                icon: "server.rack",
                title: "Where it goes",
                detail: "The request goes to the TeoPateo coach proxy and then to an AI provider to generate a reply. The proxy does not keep a long-term user account."
            )
            disclosureRow(
                icon: "scissors",
                title: "Context limit",
                detail: "The proxy trims quit-plan context to 6,000 characters before forwarding it to the AI provider."
            )
            disclosureRow(
                icon: "hand.raised.fill",
                title: "Your choice",
                detail: "Declining keeps the rest of TeoPateo usable. You can turn coach sharing off later in Privacy & Data."
            )
            if showsUnder18Notice {
                disclosureRow(
                    icon: "exclamationmark.triangle.fill",
                    title: "Extra care",
                    detail: "Because your profile age is under 18, avoid sharing full names, contact details, or anything you would not want an adult you trust to help you review."
                )
            }
        }
        .quietCard()
    }

    private var messageContext: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Message waiting")
                .font(.quitHeadline)
                .foregroundColor(QuitTheme.ink)
            Text(messagePreview)
                .font(.quitSubhead)
                .foregroundColor(QuitTheme.muted)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .quietCard()
    }

    private var actions: some View {
        VStack(spacing: Spacing.smd) {
            Button {
                allow()
                dismiss()
            } label: {
                Text("Allow coach sharing")
            }
            .buttonStyle(PrimaryActionButtonStyle(symbol: "checkmark"))
            .accessibilityIdentifier("coach-consent-allow-button")

            Button {
                decline()
                dismiss()
            } label: {
                Text("Not now")
                    .font(.quitHeadline)
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 52)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 14)
                    .background(QuitTheme.paper)
                    .cornerRadius(Radius.control)
            }
            .accessibilityIdentifier("coach-consent-decline-button")
        }
    }

    private func disclosureRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.smd) {
            Image(systemName: icon)
                .font(.system(size: IconSize.discGlyph, weight: .bold))
                .foregroundColor(QuitTheme.cocoa)
                .frame(width: IconSize.disc, height: IconSize.disc)
                .background(QuitTheme.peachSoft)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(title)
                    .font(.quitSubheadBold)
                    .foregroundColor(QuitTheme.ink)
                Text(detail)
                    .font(.quitCaptionRegular)
                    .foregroundColor(QuitTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct CoachMessageBubble: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let message: CoachMessage
    let report: (UUID) -> Void

    var body: some View {
        HStack {
            if message.isUser {
                Spacer(minLength: dynamicTypeSize.isAccessibilitySize ? 16 : 40)
            }

            CoachMessageContent(message: message, report: report)
                .lineSpacing(4)
                .padding(message.isUser ? Spacing.md : 0)
                .background(message.isUser ? QuitTheme.peachSoft : Color.clear, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                .fixedSize(horizontal: false, vertical: true)

            if !message.isUser {
                Spacer(minLength: dynamicTypeSize.isAccessibilitySize ? 0 : 16)
            }
        }
    }
}

private struct CoachMessageContent: View {
    let message: CoachMessage
    let report: (UUID) -> Void

    var body: some View {
        if message.isUser {
            Text(message.text)
                .font(.quitBody)
                .foregroundColor(QuitTheme.ink)
                .textSelection(.enabled)
        } else {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Label("Teo · AI coach", systemImage: "pawprint")
                        .font(.quitLabel)
                        .foregroundColor(QuitTheme.muted)
                        .accessibilityLabel("AI-generated coach reply")
                        .accessibilityIdentifier("coach-ai-generated-label")
                    Spacer()
                    Button {
                        report(message.id)
                    } label: {
                        Image(systemName: message.isReportedUnsafe ? "checkmark" : "flag")
                            .font(.quitLabel)
                            .foregroundColor(QuitTheme.muted)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(PressFeedbackButtonStyle())
                    .disabled(message.isReportedUnsafe)
                    .accessibilityLabel(message.isReportedUnsafe ? "Reported for review" : "Report unsafe reply")
                    .accessibilityIdentifier("coach-report-unsafe-reply-button")
                }

                CoachMarkdownText(text: message.text)
                    .foregroundColor(QuitTheme.ink)
                    .textSelection(.enabled)
            }
        }
    }
}

private struct CoachMarkdownText: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            ForEach(blocks) { block in
                blockView(block)
            }
        }
    }

    @ViewBuilder
    private func blockView(_ block: MarkdownBlock) -> some View {
        switch block.kind {
        case .paragraph:
            Text(inlineMarkdown(block.text))
                .font(.quitBody)
        case .heading:
            Text(inlineMarkdown(block.text))
                .font(.quitSubheadBold)
        case .bullet:
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                Text("-")
                    .font(.quitSubheadBold)
                Text(inlineMarkdown(block.text))
                    .font(.quitSubhead)
            }
        case .numbered:
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                Text("\(block.marker ?? 1).")
                    .font(.quitSubheadBold)
                Text(inlineMarkdown(block.text))
                    .font(.quitSubhead)
            }
        }
    }

    private var blocks: [MarkdownBlock] {
        var parsed: [MarkdownBlock] = []
        var paragraphLines: [String] = []

        func flushParagraph() {
            guard !paragraphLines.isEmpty else { return }
            parsed.append(MarkdownBlock(
                id: parsed.count,
                kind: .paragraph,
                marker: nil,
                text: paragraphLines.joined(separator: " ")
            ))
            paragraphLines = []
        }

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)

            if line.isEmpty {
                flushParagraph()
            } else if let headingText = headingText(in: line) {
                flushParagraph()
                parsed.append(MarkdownBlock(
                    id: parsed.count,
                    kind: .heading,
                    marker: nil,
                    text: headingText
                ))
            } else if let bulletText = bulletText(in: line) {
                flushParagraph()
                parsed.append(MarkdownBlock(
                    id: parsed.count,
                    kind: .bullet,
                    marker: nil,
                    text: bulletText
                ))
            } else if let numberedItem = numberedItem(in: line) {
                flushParagraph()
                parsed.append(MarkdownBlock(
                    id: parsed.count,
                    kind: .numbered,
                    marker: numberedItem.number,
                    text: numberedItem.text
                ))
            } else {
                paragraphLines.append(line)
            }
        }

        flushParagraph()
        return parsed.isEmpty
            ? [MarkdownBlock(id: 0, kind: .paragraph, marker: nil, text: text)]
            : parsed
    }

    private func inlineMarkdown(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        return (try? AttributedString(markdown: text, options: options))
            ?? AttributedString(text)
    }

    private func headingText(in line: String) -> String? {
        let markerCount = line.prefix(while: { $0 == "#" }).count
        guard (1...3).contains(markerCount) else { return nil }

        let textStart = line.index(line.startIndex, offsetBy: markerCount)
        guard textStart < line.endIndex, line[textStart] == " " else { return nil }

        return String(line[line.index(after: textStart)...])
    }

    private func bulletText(in line: String) -> String? {
        guard line.hasPrefix("- ") || line.hasPrefix("* ") else { return nil }
        return String(line.dropFirst(2))
    }

    private func numberedItem(in line: String) -> (number: Int, text: String)? {
        guard let dotIndex = line.firstIndex(of: ".") else { return nil }

        let numberText = String(line[..<dotIndex])
        guard let number = Int(numberText) else { return nil }

        let textStart = line.index(after: dotIndex)
        guard textStart < line.endIndex, line[textStart] == " " else { return nil }

        return (number, String(line[line.index(after: textStart)...]))
    }
}

private struct MarkdownBlock: Identifiable {
    enum Kind {
        case paragraph
        case heading
        case bullet
        case numbered
    }

    let id: Int
    let kind: Kind
    let marker: Int?
    let text: String
}

private struct CoachKeyboardDismissal: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.scrollDismissesKeyboard(.interactively)
        } else {
            content
        }
    }
}
