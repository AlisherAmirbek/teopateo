import SwiftUI

struct NotificationSettingsView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @EnvironmentObject private var subscriptionStore: SubscriptionStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            RootScreen {
                ScreenHeader(
                    eyebrow: "Notifications",
                    title: "Choose the moments worth interrupting."
                )
                StatusBanner(status: store.lastSaveStatus, persistenceError: store.persistenceError)
                permissionCard

                ForEach(NotificationKind.userVisibleCases, id: \.self) { kind in
                    reminderCard(kind)
                }

                schedulePreview
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                    .foregroundColor(QuitTheme.cocoa)
                    .accessibilityIdentifier("notification-close-button")
                }
            }
        }
        .onAppear {
            store.refreshNotificationAuthorization()
            disableRiskyWindowReminderIfNeeded()
        }
        .onChange(of: subscriptionStore.isPremium) { _ in
            disableRiskyWindowReminderIfNeeded()
        }
    }

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            HStack(alignment: .top, spacing: Spacing.smd) {
                Image(systemName: store.notificationPermissionStatus.canScheduleNotifications ? "bell.badge.fill" : "bell.slash")
                    .font(.system(size: IconSize.discGlyph, weight: .bold))
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: IconSize.disc, height: IconSize.disc)
                    .background(QuitTheme.peachSoft)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(store.notificationPermissionStatus.title)
                        .font(.quitHeadline)
                    Text(permissionMessage)
                        .font(.quitCaptionRegular)
                        .foregroundColor(QuitTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !store.notificationPermissionStatus.canScheduleNotifications &&
                store.notificationPermissionStatus != .denied {
                Button("Allow notifications") {
                    store.requestNotificationAuthorization()
                }
                .buttonStyle(QuietButtonStyle())
            }
        }
        .quietCard()
    }

    @ViewBuilder
    private func reminderCard(_ kind: NotificationKind) -> some View {
        if kind == .riskyWindow && !subscriptionStore.hasAccess(to: .riskyWindowReminders) {
            lockedRiskyWindowReminderCard
        } else {
            reminderSettingsCard(kind)
        }
    }

    private func reminderSettingsCard(_ kind: NotificationKind) -> some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Toggle(
                isOn: Binding(
                    get: { store.notificationSettings.isEnabled(kind) },
                    set: { store.setNotificationEnabled(kind, isEnabled: $0) }
                )
            ) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(kind.title)
                        .font(.quitHeadline)
                    Text(kind.detail)
                        .font(.quitCaptionRegular)
                        .foregroundColor(QuitTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .toggleStyle(SwitchToggleStyle(tint: QuitTheme.cocoa))
            .accessibilityIdentifier("notification-\(kind.rawValue)-toggle")

            if kind.supportsFixedTime, let time = store.notificationSettings.time(for: kind) {
                DatePicker(
                    "Time",
                    selection: timeBinding(for: kind, fallback: time),
                    displayedComponents: .hourAndMinute
                )
                .font(.quitSubhead)
                .disabled(!store.notificationSettings.isEnabled(kind))
                .opacity(store.notificationSettings.isEnabled(kind) ? 1 : 0.55)
            }

            if kind == .riskyWindow {
                riskyWindowPreview
            }
        }
        .quietCard()
    }

    private var lockedRiskyWindowReminderCard: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            HStack(alignment: .top, spacing: Spacing.smd) {
                Image(systemName: "lock.fill")
                    .font(.system(size: IconSize.discGlyph, weight: .bold))
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: IconSize.disc, height: IconSize.disc)
                    .background(QuitTheme.peachSoft)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Risk-window reminders")
                        .font(.quitHeadline)
                    Text("Premium learns from your craving history and warns you before the times that tend to be hardest.")
                        .font(.quitCaptionRegular)
                        .foregroundColor(QuitTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button("See Premium support") {
                subscriptionStore.presentPaywall(for: .riskyWindowReminders)
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityIdentifier("unlock-risky-window-reminders-button")
        }
        .quietCard()
    }

    private var riskyWindowPreview: some View {
        let windows = store.calculatedInsights.riskWindows

        return VStack(alignment: .leading, spacing: Spacing.sm) {
            Divider()
            if windows.isEmpty {
                Text("Risk-window reminders start after you log a few cravings with timestamps.")
                    .font(.quitCaptionRegular)
                    .foregroundColor(QuitTheme.muted)
            } else {
                ForEach(windows.prefix(3)) { window in
                    HStack {
                        Image(systemName: "clock")
                            .foregroundColor(QuitTheme.faint)
                        Text("Warn 30 minutes before \(window.startLabel)")
                            .font(.quitCaption)
                        Spacer()
                        Text(window.shareSummary)
                            .font(.quitCaption)
                            .foregroundColor(QuitTheme.muted)
                    }
                }
            }
        }
    }

    private var schedulePreview: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text("Scheduled")
                .font(.quitHeadline)

            if store.plannedNotificationItems.isEmpty {
                Text(emptyScheduleMessage)
                    .font(.quitSubhead)
                    .foregroundColor(QuitTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(store.plannedNotificationItems, id: \.identifier) { item in
                    HStack(alignment: .top, spacing: Spacing.smd) {
                        Text(item.time.displayLabel)
                            .font(.quitCaption)
                            .foregroundColor(QuitTheme.cocoa)
                            .frame(width: 76, alignment: .leading)

                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text(item.title)
                                .font(.quitCaption)
                            Text(item.body)
                                .font(.quitCaptionRegular)
                                .foregroundColor(QuitTheme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .quietCard()
    }

    private var permissionMessage: String {
        switch store.notificationPermissionStatus {
        case .unknown:
            return "TeoPateo is checking whether iOS allows local reminders."
        case .notDetermined:
            return "Reminders are opt-in. iOS will ask before anything is scheduled."
        case .denied:
            return "iOS is blocking reminders for TeoPateo. Change this in Settings to schedule them."
        case .authorized, .provisional, .ephemeral:
            return "Enabled reminders will be scheduled locally on this device."
        }
    }

    private var emptyScheduleMessage: String {
        if store.notificationSettings.riskyWindowEnabled &&
            !store.notificationSettings.hasEnabledRemindersExcludingRiskWindow {
            return "Risk-window reminders are enabled, but TeoPateo needs more craving history before scheduling one."
        }
        return "Turn on a reminder above to build the local schedule."
    }

    private func timeBinding(
        for kind: NotificationKind,
        fallback: ReminderTime
    ) -> Binding<Date> {
        Binding(
            get: {
                date(for: store.notificationSettings.time(for: kind) ?? fallback)
            },
            set: { date in
                store.updateNotificationTime(kind, time: reminderTime(from: date))
            }
        )
    }

    private func date(for time: ReminderTime) -> Date {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        return calendar.date(
            byAdding: .minute,
            value: time.minuteOfDay,
            to: startOfDay
        ) ?? Date()
    }

    private func reminderTime(from date: Date) -> ReminderTime {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return ReminderTime(
            hour: components.hour ?? 0,
            minute: components.minute ?? 0
        )
    }

    private func disableRiskyWindowReminderIfNeeded() {
        guard
            !subscriptionStore.hasAccess(to: .riskyWindowReminders),
            store.notificationSettings.riskyWindowEnabled
        else {
            return
        }
        store.setNotificationEnabled(.riskyWindow, isEnabled: false)
    }
}

private extension NotificationSettings {
    var hasEnabledRemindersExcludingRiskWindow: Bool {
        morningPlanEnabled ||
            postMealEnabled ||
            eveningCheckInEnabled
    }
}
