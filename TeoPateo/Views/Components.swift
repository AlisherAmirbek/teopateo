import SwiftUI

struct FlexibleTags: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let items: [String]
    @Binding var selected: Set<String>

    private var columns: [GridItem] {
        [
            GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 148 : 104), spacing: Spacing.sm)
        ]
    }

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: Spacing.sm) {
            ForEach(items, id: \.self) { item in
                let isSelected = selected.contains(item)
                Button {
                    Haptics.selection()
                    if isSelected {
                        selected.remove(item)
                    } else {
                        selected.insert(item)
                    }
                } label: {
                    Text(L10n.key(item))
                        .font(.quitCaption)
                        .foregroundColor(isSelected ? QuitTheme.onCocoa : QuitTheme.cocoa)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 24)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 6)
                        .background(isSelected ? QuitTheme.cocoa : QuitTheme.peachSoft)
                        .cornerRadius(Radius.card)
                }
                .accessibilityLabel(L10n.string(item))
                .accessibilityValue(L10n.selectedState(isSelected))
                .accessibilityHint(isSelected ? L10n.string("Double-tap to deselect.") : L10n.string("Double-tap to select."))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("tag-\(item)")
            }
        }
    }
}

struct ScreenHeader: View {
    let eyebrow: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(L10n.key(eyebrow))
                .accessibilityHidden(true)
                .typeLabel()
            Text(L10n.key(title))
                .typeDisplay()
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, Spacing.smd)
    }
}

struct RootScreen<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        GeometryReader { proxy in
            let metrics = AdaptiveScreenMetrics(
                width: proxy.size.width,
                horizontalSizeClass: horizontalSizeClass,
                dynamicTypeSize: dynamicTypeSize
            )

            ZStack {
                QuitTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: metrics.cardSpacing) {
                        content
                    }
                    .padding(.horizontal, metrics.horizontalPadding)
                    .padding(.top, metrics.verticalPadding)
                    .padding(.bottom, metrics.verticalPadding)
                    .frame(maxWidth: metrics.readingMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

struct AdaptiveScreenMetrics {
    let width: CGFloat
    let horizontalSizeClass: UserInterfaceSizeClass?
    let dynamicTypeSize: DynamicTypeSize

    var usesWideLayout: Bool {
        horizontalSizeClass == .regular && width >= 760 && !dynamicTypeSize.isAccessibilitySize
    }

    var horizontalPadding: CGFloat {
        usesWideLayout ? 32 : 24
    }

    var verticalPadding: CGFloat {
        usesWideLayout ? 28 : 24
    }

    var contentMaxWidth: CGFloat {
        usesWideLayout ? 1080 : 620
    }

    var readingMaxWidth: CGFloat {
        usesWideLayout ? 680 : 620
    }

    var cardSpacing: CGFloat {
        Spacing.md
    }

    var columnSpacing: CGFloat {
        Spacing.md
    }
}

struct StatusBanner: View {
    let status: SaveStatus
    let persistenceError: String?

    var body: some View {
        if let message = persistenceError ?? status.message {
            Text(message)
                .font(.quitCaption)
                .foregroundColor(status.isFailure || persistenceError != nil ? QuitTheme.cocoa : QuitTheme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background((status.isFailure || persistenceError != nil ? QuitTheme.peach : QuitTheme.sage).opacity(0.5))
                .cornerRadius(Radius.control)
        }
    }
}

struct MedicalBoundaryNotice: View {
    var title = "TeoPateo is quit support, not medical care."
    var detail = "For medication, nicotine replacement, withdrawal symptoms, pregnancy, chest pain, severe mood changes, or treatment questions, talk with a doctor, pharmacist, or quitline counselor."

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.smd) {
            Image(systemName: "cross.case.fill")
                .font(.system(size: IconSize.discGlyph, weight: .bold))
                .foregroundColor(QuitTheme.cocoa)
                .frame(width: IconSize.disc, height: IconSize.disc)
                .background(QuitTheme.peachSoft)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(L10n.key(title))
                    .font(.quitSubheadBold)
                    .foregroundColor(QuitTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L10n.key(detail))
                    .font(.quitCaptionRegular)
                    .foregroundColor(QuitTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .quietCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("medical-boundary-notice")
    }
}

struct PrivacyAndDataView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @State private var isPolicyPresented = false
    @State private var isDeleteConfirmationPresented = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Privacy & Data")
                .font(.quitHeadline)
                .foregroundColor(QuitTheme.ink)

            dataFlowSummary

            Toggle(
                "AI coach data sharing",
                isOn: Binding(
                    get: { store.canSendCoachDataOffDevice },
                    set: { isEnabled in
                        if isEnabled {
                            store.grantCoachDataConsent()
                        } else {
                            store.revokeCoachDataConsent()
                        }
                    }
                )
            )
            .font(.quitSubheadBold)
            .tint(QuitTheme.cocoa)
            .accessibilityIdentifier("privacy-coach-consent-toggle")

            HStack(spacing: Spacing.smd) {
                Button {
                    isPolicyPresented = true
                } label: {
                    Label("View policy", systemImage: "doc.text")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(QuietButtonStyle())
                .accessibilityIdentifier("privacy-policy-button")

                Link(destination: PrivacyPolicyCopy.onlineURL) {
                    Image(systemName: "safari")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(QuitTheme.cocoa)
                        .frame(width: 52, height: 52)
                        .background(QuitTheme.peachSoft)
                        .cornerRadius(Radius.control)
                }
                .accessibilityLabel("Open online privacy policy")
            }

            Button {
                isDeleteConfirmationPresented = true
            } label: {
                Label("Delete local data", systemImage: "trash")
                    .font(.quitHeadline)
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 52)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 14)
                    .background(QuitTheme.background)
                    .cornerRadius(Radius.control)
            }
            .accessibilityIdentifier("privacy-delete-local-data-button")
        }
        .quietCard()
        .sheet(isPresented: $isPolicyPresented) {
            PrivacyPolicySheet()
        }
        .alert("Delete local data?", isPresented: $isDeleteConfirmationPresented) {
            Button("Delete", role: .destructive) {
                store.deleteAllLocalData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes your quit plan, onboarding profile, check-ins, cravings, slips, coach chats, reasons, activities, risky situations, notification settings, and coach sharing consent from this device.")
        }
    }

    private var dataFlowSummary: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            privacyRow(
                title: "Stored on this device",
                detail: "Quit plan, profile, check-ins, cravings, slips, reasons, activities, risky situations, coach chats, and notification settings."
            )
            privacyRow(
                title: "Shared only for coach replies",
                detail: "When coach sharing is on, TeoPateo sends your message plus limited quit context through the coach proxy to an AI provider."
            )
            privacyRow(
                title: "Crash diagnostics",
                detail: "Release builds send crash and non-fatal error diagnostics without your quit-plan content or default personal information."
            )
            privacyRow(
                title: "Not used for tracking",
                detail: "TeoPateo does not sell data or use coach data for ads."
            )
        }
    }

    private func privacyRow(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title)
                .font(.quitCaption)
                .foregroundColor(QuitTheme.faint)
                .textCase(.uppercase)
            Text(detail)
                .font(.quitSubhead)
                .foregroundColor(QuitTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

}

private struct PrivacyPolicySheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            QuitTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    HStack(alignment: .top, spacing: Spacing.smd) {
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text("Privacy Policy")
                                .font(.quitTitle)
                                .foregroundColor(QuitTheme.ink)
                            Text("Effective \(PrivacyPolicyCopy.effectiveDate)")
                                .font(.quitSubhead)
                                .foregroundColor(QuitTheme.muted)
                        }

                        Spacer()

                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: IconSize.buttonGlyph, weight: .bold))
                                .foregroundColor(QuitTheme.cocoa)
                                .frame(width: IconSize.button, height: IconSize.button)
                                .background(QuitTheme.peachSoft)
                                .clipShape(Circle())
                        }
                        .accessibilityLabel("Close privacy policy")
                    }

                    ForEach(PrivacyPolicyCopy.sections) { section in
                        VStack(alignment: .leading, spacing: Spacing.sm) {
                            Text(section.title)
                                .font(.quitHeadline)
                                .foregroundColor(QuitTheme.ink)
                            Text(section.body)
                                .font(.quitSubhead)
                                .foregroundColor(QuitTheme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .quietCard()
                    }
                }
                .padding(24)
            }
        }
    }
}

private enum PrivacyPolicyCopy {
    static let effectiveDate = "July 12, 2026"
    static let onlineURL = URL(string: "https://teopateo.app/privacy")!

    static let sections = [
        PrivacyPolicySection(
            title: "What TeoPateo Stores Locally",
            body: "TeoPateo stores your quit plan, onboarding profile, smoking background, check-ins, cravings, slips, triggers, reasons, replacement activities, risky situations, coach chats, and notification settings on this device."
        ),
        PrivacyPolicySection(
            title: "What Leaves This Device",
            body: "Most app data stays local. If you turn on AI coach sharing and send a coach message, TeoPateo sends your message and a limited quit-plan context to the TeoPateo coach proxy. That context may include smoking history, check-ins, cravings, slips, triggers, reasons, and replacement activities."
        ),
        PrivacyPolicySection(
            title: "AI Provider",
            body: "The coach proxy forwards the request to an AI provider, currently OpenRouter, to generate a reply. The proxy trims quit-plan context to 6,000 characters before forwarding it and does not maintain a long-term user account."
        ),
        PrivacyPolicySection(
            title: "Crash Diagnostics",
            body: "Release builds use Sentry to receive crash reports and handled-error diagnostics. These reports can include device and operating-system details and stack traces, but TeoPateo disables default personal information and does not attach your quit-plan or coach-message content."
        ),
        PrivacyPolicySection(
            title: "Retention",
            body: "Your local data remains on this device until you delete it or remove the app. Coach requests are used to return a reply. Production provider configuration should prefer no retention and no training on your data."
        ),
        PrivacyPolicySection(
            title: "Deletion and Export",
            body: "You can delete local TeoPateo data from Privacy & Data in the app. You can request an export of data TeoPateo controls through the online privacy policy contact path."
        ),
        PrivacyPolicySection(
            title: "Under 18",
            body: "If your profile age is under 18, TeoPateo asks you to use extra care with the AI coach and avoid sharing full names, contact details, or information you would not want a trusted adult to help you review."
        ),
        PrivacyPolicySection(
            title: "Tracking",
            body: "TeoPateo does not sell your data and does not use health-related coach data for advertising or cross-app tracking."
        )
    ]
}

private struct PrivacyPolicySection: Identifiable {
    let id = UUID()
    let title: String
    let body: String
}

struct MotivationVaultView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: TeoPateoStore

    @State private var newReason = ""
    @State private var editingReasonID: UUID?
    @State private var editReason = ""

    var body: some View {
        ZStack {
            QuitTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    header
                    StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
                    primaryPreview
                    reasonList
                    addReason
                }
                .padding(24)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            ScreenHeader(
                eyebrow: "Motivation vault",
                title: "Keep the reason you want in a craving."
            )
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: IconSize.buttonGlyph, weight: .bold))
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: IconSize.button, height: IconSize.button)
                    .background(QuitTheme.peachSoft)
                    .clipShape(Circle())
            }
            .accessibilityLabel("Close motivation vault")
        }
    }

    private var primaryPreview: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Shown in craving mode")
                .font(.quitHeadline)
            Text(store.reasonForCravingMode())
                .font(.quitSubhead)
                .foregroundColor(QuitTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .quietCard()
    }

    private var reasonList: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text("Saved reasons")
                .font(.quitHeadline)

            if store.userReasons.isEmpty {
                Text("Add one short, specific reason. It will appear when a craving starts.")
                    .font(.quitSubhead)
                    .foregroundColor(QuitTheme.muted)
            } else {
                ForEach(store.userReasons) { reason in
                    reasonRow(reason, index: index(of: reason.id))
                }
            }
        }
        .quietCard()
    }

    @ViewBuilder
    private func reasonRow(_ reason: UserReason, index: Int) -> some View {
        if editingReasonID == reason.id {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                TextField("Reason", text: $editReason)
                    .textFieldStyle(QuietFieldStyle())
                HStack(spacing: Spacing.smd) {
                    Button("Save reason") {
                        store.updateUserReason(reason.id, text: editReason)
                        editingReasonID = nil
                    }
                    .buttonStyle(QuietButtonStyle())
                    Button("Cancel") {
                        editingReasonID = nil
                    }
                    .font(.quitCaption)
                    .foregroundColor(QuitTheme.muted)
                }
            }
            .padding(.vertical, 4)
        } else {
            HStack(alignment: .top, spacing: Spacing.smd) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(reason.text)
                        .font(.quitSubheadBold)
                        .foregroundColor(QuitTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(reason.isPrimary ? "Primary reason" : "Saved reason")
                        .font(.quitCaption)
                        .foregroundColor(QuitTheme.muted)
                }
                Spacer()
                if !reason.isPrimary {
                    Button("Use") {
                        store.setPrimaryUserReason(reason.id)
                    }
                    .font(.quitCaption)
                    .foregroundColor(QuitTheme.cocoa)
                }
                priorityButtons(
                    index: index,
                    count: store.userReasons.count,
                    moveUp: { store.moveUserReason(reason.id, direction: -1) },
                    moveDown: { store.moveUserReason(reason.id, direction: 1) }
                )
                iconButton(systemName: "pencil", title: "Edit reason") {
                    editingReasonID = reason.id
                    editReason = reason.text
                }
                iconButton(systemName: "trash", title: "Remove reason") {
                    store.deleteUserReason(reason.id)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var addReason: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text("Add reason")
                .font(.quitHeadline)
            TextField("Example: I want mornings without chest tightness.", text: $newReason)
                .textFieldStyle(QuietFieldStyle())
            Button("Add to vault") {
                store.addUserReason(newReason, isPrimary: store.userReasons.isEmpty)
                newReason = ""
            }
            .buttonStyle(PrimaryActionButtonStyle(symbol: "plus"))
        }
        .quietCard()
    }

    private func priorityButtons(
        index: Int,
        count: Int,
        moveUp: @escaping () -> Void,
        moveDown: @escaping () -> Void
    ) -> some View {
        VStack(spacing: Spacing.xs) {
            iconButton(systemName: "chevron.up", title: "Move reason up", action: moveUp)
                .disabled(index <= 0)
                .opacity(index <= 0 ? 0.38 : 1)
            iconButton(systemName: "chevron.down", title: "Move reason down", action: moveDown)
                .disabled(index >= count - 1)
                .opacity(index >= count - 1 ? 0.38 : 1)
        }
    }

    private func iconButton(
        systemName: String,
        title: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: IconSize.discGlyph, weight: .bold))
                .foregroundColor(QuitTheme.cocoa)
                .frame(width: IconSize.disc, height: IconSize.disc)
                .background(QuitTheme.peachSoft)
                .clipShape(Circle())
        }
        .accessibilityLabel(title)
    }

    private func index(of id: UUID) -> Int {
        store.userReasons.firstIndex { $0.id == id } ?? 0
    }
}
