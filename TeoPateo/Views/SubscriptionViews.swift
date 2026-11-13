import Foundation
import SwiftUI

struct PremiumPaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var subscriptionStore: SubscriptionStore

    let feature: PremiumFeature

    @State private var statusMessage: String?

    var body: some View {
        NavigationView {
            RootScreen {
                ScreenHeader(
                    eyebrow: "TeoPateo Premium",
                    title: "Stay supported through cravings, slips, and restarts."
                )

                includedSupport
                planOptions

                if let message = availabilityMessage {
                    Text(message)
                        .font(.quitCaption)
                        .foregroundColor(QuitTheme.cocoa)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(QuitTheme.peachSoft)
                        .cornerRadius(Radius.control)
                }

                restoreAndManage

                Text("No payment is needed for basic planning, daily check-ins, progress, quitline support, or the free craving fallback.")
                    .font(.quitCaptionRegular)
                    .foregroundColor(QuitTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        subscriptionStore.dismissPaywall()
                        dismiss()
                    }
                    .tint(QuitTheme.cocoa)
                    .accessibilityIdentifier("premium-paywall-close-button")
                }
            }
        }
        .onAppear {
            Task {
                await subscriptionStore.loadProducts()
            }
        }
        .onChange(of: subscriptionStore.isPremium) { isPremium in
            guard isPremium else { return }
            subscriptionStore.dismissPaywall()
            dismiss()
        }
    }

    private var availabilityMessage: String? {
        statusMessage ?? subscriptionStore.lastErrorMessage
    }

    /// Every Premium feature with what free users have instead; the one that opened the paywall leads, highlighted.
    private var includedSupport: some View {
        let features = [feature] + PremiumFeature.allCases.filter { $0 != feature }
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("What Premium unlocks")
                .typeSection()
                .padding(.bottom, Spacing.xs)
            ForEach(features) { item in
                premiumFeatureRow(item, highlighted: item == feature)
            }
        }
    }

    private func premiumFeatureRow(_ item: PremiumFeature, highlighted: Bool) -> some View {
        HStack(alignment: .top, spacing: Spacing.smd) {
            Image(systemName: item.symbol)
                .font(.system(size: IconSize.discGlyph, weight: .bold))
                .foregroundColor(QuitTheme.cocoa)
                .frame(width: IconSize.disc, height: IconSize.disc)
                .background(highlighted ? QuitTheme.paper : QuitTheme.peachSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(item.title)
                    .font(.quitHeadline)
                    .foregroundColor(QuitTheme.ink)
                Text(item.summary)
                    .font(.quitSubhead)
                    .foregroundColor(QuitTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Free: \(item.freeAlternative)")
                    .font(.quitCaption)
                    .foregroundColor(QuitTheme.faint)
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(highlighted ? QuitTheme.peachSoft : QuitTheme.paper, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .strokeBorder(highlighted ? QuitTheme.cocoa.opacity(0.35) : QuitTheme.line, lineWidth: highlighted ? 1.5 : 1)
        )
        .accessibilityElement(children: .combine)
    }

    private var planOptions: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Text("Choose your support")
                .typeSection()

            planOption(.yearly, badge: "Best value")
            planOption(.monthly, badge: nil)
        }
    }

    private func planOption(_ plan: SubscriptionPlan, badge: String?) -> some View {
        let product = subscriptionStore.product(for: plan)
        let hasTrial = subscriptionStore.isEligibleForIntroductoryOffer(on: plan)
        let title = plan == .yearly ? "Yearly" : "Monthly"
        let price = product?.displayPrice ?? (plan == .yearly ? "$59.99" : "$9.99")
        let detail: String
        if hasTrial {
            detail = "7-day free trial, then \(price). Auto-renews until cancelled."
        } else {
            detail = "\(price). Auto-renews until cancelled."
        }

        return Button {
            purchase(plan)
        } label: {
            HStack(alignment: .top, spacing: Spacing.smd) {
                Image(systemName: plan == .yearly ? "calendar" : "calendar.badge.clock")
                    .font(.system(size: IconSize.discGlyph, weight: .bold))
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: IconSize.disc, height: IconSize.disc)
                    .background(QuitTheme.peachSoft)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(spacing: Spacing.sm) {
                        Text(title)
                            .font(.quitHeadline)
                            .foregroundColor(QuitTheme.ink)
                        if let badge {
                            Text(badge)
                                .font(.quitCaption)
                                .foregroundColor(QuitTheme.onSage)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(QuitTheme.sage)
                                .cornerRadius(Radius.small)
                        }
                    }
                    Text(detail)
                        .typeBodySecondary()
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                if isPlanInProgress(plan) || subscriptionStore.isLoadingProducts {
                    ProgressView()
                        .tint(QuitTheme.cocoa)
                        .padding(.top, 8)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(QuitTheme.faint)
                        .padding(.top, 10)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(QuitTheme.paper)
            .cornerRadius(Radius.card)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(subscriptionStore.isProcessingPurchase || subscriptionStore.isLoadingProducts)
        .opacity(subscriptionStore.isLoadingProducts ? 0.58 : 1)
        .accessibilityIdentifier("premium-purchase-\(plan.rawValue)-button")
    }

    private var restoreAndManage: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            Button("Restore purchases") {
                restorePurchases()
            }
            .buttonStyle(QuietButtonStyle())
            .disabled(subscriptionStore.isProcessingPurchase)
            .accessibilityIdentifier("restore-purchases-button")

            Link("Manage subscription", destination: Self.manageSubscriptionsURL)
                .font(.quitSubheadBold)
                .foregroundColor(QuitTheme.cocoa)
                .accessibilityIdentifier("manage-subscription-link")
        }
        .quietCard()
    }

    private func isPlanInProgress(_ plan: SubscriptionPlan) -> Bool {
        if case let .purchasing(purchasingPlan) = subscriptionStore.operation {
            return purchasingPlan == plan
        }
        return false
    }

    private func purchase(_ plan: SubscriptionPlan) {
        Task {
            switch await subscriptionStore.purchase(plan) {
            case .purchased:
                statusMessage = "Premium is ready."
            case .cancelled:
                statusMessage = nil
            case .pending:
                statusMessage = "Your purchase is waiting for approval. Premium will unlock when Apple confirms it."
            case let .failed(message):
                statusMessage = message
            }
        }
    }

    private func restorePurchases() {
        Task {
            let restored = await subscriptionStore.restorePurchases()
            if restored {
                statusMessage = subscriptionStore.isPremium
                    ? "Your Premium access has been restored."
                    : "No active TeoPateo Premium subscription was found."
            } else {
                statusMessage = subscriptionStore.lastErrorMessage
            }
        }
    }

    static let manageSubscriptionsURL = URL(string: "https://apps.apple.com/account/subscriptions")!
}

/// A voluntary offer immediately after a user has received their personalized
/// quit plan. It always retains a clear free path so support is never held
/// behind a purchase decision.
struct OnboardingSubscriptionOfferView: View {
    @EnvironmentObject private var subscriptionStore: SubscriptionStore

    let finishOnboarding: () -> Void

    @State private var statusMessage: String?

    var body: some View {
        ZStack {
            QuitTheme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    ScreenHeader(
                        eyebrow: "Your plan is ready",
                        title: "Choose the support that fits your quit."
                    )

                    VStack(alignment: .leading, spacing: Spacing.smd) {
                        Text("Choose your support")
                            .typeSection()

                        planOption(.monthly, badge: nil, savingsNote: nil)
                        planOption(
                            .yearly,
                            badge: "Best value",
                            savingsNote: "Save 50% compared with monthly."
                        )
                    }

                    if let message = availabilityMessage {
                        Text(message)
                            .font(.quitCaption)
                            .foregroundColor(QuitTheme.cocoa)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(QuitTheme.peachSoft)
                            .cornerRadius(Radius.control)
                    }

                    Button("Restore purchases") {
                        restorePurchases()
                    }
                    .font(.quitCaption)
                    .foregroundColor(QuitTheme.cocoa)
                    .disabled(subscriptionStore.isProcessingPurchase)
                    .accessibilityIdentifier("onboarding-restore-purchases-button")

                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 132)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Spacing.xs) {
                Button {
                    finishOnboarding()
                } label: {
                    Text("Continue with free version")
                        .font(.quitLabel)
                        .foregroundColor(QuitTheme.muted)
                        .underline()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(PlainButtonStyle())
                .accessibilityIdentifier("onboarding-continue-free-button")

                Text("Free keeps your quit plan and essential craving support.")
                    .font(.quitCaptionRegular)
                    .foregroundColor(QuitTheme.faint)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .padding(.top, 6)
            .padding(.bottom, 8)
            .background(QuitTheme.background)
        }
        .onAppear {
            guard !subscriptionStore.isPremium else {
                finishOnboarding()
                return
            }

            Task {
                await subscriptionStore.loadProducts()
                if subscriptionStore.isPremium {
                    finishOnboarding()
                }
            }
        }
        .onChange(of: subscriptionStore.isPremium) { isPremium in
            if isPremium {
                finishOnboarding()
            }
        }
    }

    private var availabilityMessage: String? {
        statusMessage ?? subscriptionStore.lastErrorMessage
    }

    private func planOption(
        _ plan: SubscriptionPlan,
        badge: String?,
        savingsNote: String?
    ) -> some View {
        let product = subscriptionStore.product(for: plan)
        let hasTrial = subscriptionStore.isEligibleForIntroductoryOffer(on: plan)
        let title = plan == .yearly ? "Yearly" : "Monthly"
        let price = product?.displayPrice ?? (plan == .yearly ? "$59.99" : "$9.99")
        let period = plan == .yearly ? "year" : "month"
        let detail = hasTrial
            ? "Renews automatically after the trial. Cancel anytime."
            : "Renews automatically. Cancel anytime."

        return Button {
            purchase(plan)
        } label: {
            HStack(alignment: .top, spacing: Spacing.smd) {
                Image(systemName: plan == .yearly ? "calendar" : "calendar.badge.clock")
                    .font(.system(size: IconSize.discGlyph, weight: .bold))
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: IconSize.disc, height: IconSize.disc)
                    .background(QuitTheme.peachSoft)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(spacing: Spacing.sm) {
                        Text(title)
                            .font(.quitHeadline)
                            .foregroundColor(QuitTheme.ink)
                        if let badge {
                            Text(badge)
                                .font(.quitCaption)
                                .foregroundColor(QuitTheme.onSage)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(QuitTheme.sage)
                                .cornerRadius(Radius.small)
                        }
                    }

                    HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                        if plan == .yearly {
                            Text("$120")
                                .font(.quitSubhead)
                                .foregroundColor(QuitTheme.faint)
                                .strikethrough()
                        }
                        Text(price)
                            .font(.quitSection)
                            .foregroundColor(QuitTheme.ink)
                        Text("per \(period)")
                            .font(.quitCaptionRegular)
                            .foregroundColor(QuitTheme.muted)
                    }

                    if hasTrial {
                        Text("7 days free")
                            .font(.quitCaption)
                            .foregroundColor(QuitTheme.cocoa)
                    }

                    Text(detail)
                        .typeBodySecondary()
                        .fixedSize(horizontal: false, vertical: true)

                    if let savingsNote {
                        Text(savingsNote)
                            .font(.quitCaption)
                            .foregroundColor(QuitTheme.cocoa)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 8)

                if isPlanInProgress(plan) || subscriptionStore.isLoadingProducts {
                    ProgressView()
                        .tint(QuitTheme.cocoa)
                        .padding(.top, 8)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(QuitTheme.faint)
                        .padding(.top, 10)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(QuitTheme.paper)
            .cornerRadius(Radius.card)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(subscriptionStore.isProcessingPurchase || subscriptionStore.isLoadingProducts)
        .opacity(subscriptionStore.isLoadingProducts ? 0.58 : 1)
        .accessibilityIdentifier("onboarding-purchase-\(plan.rawValue)-button")
    }

    private func isPlanInProgress(_ plan: SubscriptionPlan) -> Bool {
        if case let .purchasing(purchasingPlan) = subscriptionStore.operation {
            return purchasingPlan == plan
        }
        return false
    }

    private func purchase(_ plan: SubscriptionPlan) {
        Task {
            switch await subscriptionStore.purchase(plan) {
            case .purchased:
                finishOnboarding()
            case .cancelled:
                statusMessage = nil
            case .pending:
                statusMessage = "Your purchase is waiting for approval. Premium will unlock when Apple confirms it."
            case let .failed(message):
                statusMessage = message
            }
        }
    }

    private func restorePurchases() {
        Task {
            let restored = await subscriptionStore.restorePurchases()
            if restored, subscriptionStore.isPremium {
                finishOnboarding()
            } else if restored {
                statusMessage = "No active TeoPateo Premium subscription was found."
            } else {
                statusMessage = subscriptionStore.lastErrorMessage
            }
        }
    }
}

struct SubscriptionAccountCard: View {
    @EnvironmentObject private var subscriptionStore: SubscriptionStore
    @Environment(\.openURL) private var openURL

    @State private var statusMessage: String?
    let explorePremium: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.smd) {
            HStack(alignment: .top, spacing: Spacing.smd) {
                Image(systemName: subscriptionStore.isPremium ? "checkmark.seal.fill" : "sparkles")
                    .font(.system(size: IconSize.discGlyph, weight: .bold))
                    .foregroundColor(QuitTheme.cocoa)
                    .frame(width: IconSize.disc, height: IconSize.disc)
                    .background(QuitTheme.peachSoft)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(subscriptionTitle)
                        .typeSection()
                    Text(subscriptionDetail)
                        .typeBodySecondary()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if subscriptionStore.isPremium {
                Button("Manage subscription") {
                    openURL(PremiumPaywallView.manageSubscriptionsURL)
                }
                .buttonStyle(QuietButtonStyle())
                .accessibilityIdentifier("manage-subscription-button")
            } else {
                Button("Explore Premium") {
                    explorePremium()
                }
                .buttonStyle(QuietButtonStyle())
                .accessibilityIdentifier("open-premium-paywall-button")
            }

            Button("Restore purchases") {
                restorePurchases()
            }
            .font(.quitCaption)
            .foregroundColor(QuitTheme.cocoa)
            .disabled(subscriptionStore.isProcessingPurchase)
            .accessibilityIdentifier("subscription-card-restore-button")

            if let statusMessage {
                Text(statusMessage)
                    .font(.quitCaption)
                    .foregroundColor(QuitTheme.cocoa)
            }
        }
        .quietCard()
    }

    private var subscriptionTitle: String {
        guard let entitlement = subscriptionStore.entitlement.premiumEntitlement else {
            return "TeoPateo Premium"
        }
        return entitlement.isTrial ? "Premium trial active" : "Premium active"
    }

    private var subscriptionDetail: String {
        guard let entitlement = subscriptionStore.entitlement.premiumEntitlement else {
            return "Full guided support is available when you want more help through cravings and restarts."
        }
        guard let expirationDate = entitlement.expirationDate else {
            return "Your Premium support is active."
        }
        return "Active through \(expirationDate.formatted(date: .abbreviated, time: .omitted))."
    }

    private func restorePurchases() {
        Task {
            let restored = await subscriptionStore.restorePurchases()
            if restored {
                statusMessage = subscriptionStore.isPremium
                    ? "Your Premium access is active."
                    : "No active TeoPateo Premium subscription was found."
            } else {
                statusMessage = subscriptionStore.lastErrorMessage
            }
        }
    }
}

struct PremiumFeaturePreview: View {
    @EnvironmentObject private var subscriptionStore: SubscriptionStore

    let feature: PremiumFeature
    let eyebrow: String
    let title: String
    let freeSupportMessage: String
    let freeActions: [FreeSupportAction]

    var body: some View {
        RootScreen {
            ScreenHeader(eyebrow: eyebrow, title: title)

            VStack(alignment: .leading, spacing: Spacing.smd) {
                Label(feature.title, systemImage: "lock.fill")
                    .font(.quitHeadline)
                    .foregroundColor(QuitTheme.cocoa)
                Text(feature.summary)
                    .typeBodySecondary()
                    .fixedSize(horizontal: false, vertical: true)
                Button("See Premium support") {
                    subscriptionStore.presentPaywall(for: feature)
                }
                .buttonStyle(PrimaryActionButtonStyle())
                .accessibilityIdentifier("unlock-\(feature.rawValue)-button")
            }
            .quietCard()

            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Available free now")
                    .typeSection()
                Text(freeSupportMessage)
                    .typeBodySecondary()
                    .fixedSize(horizontal: false, vertical: true)
                // full-width rows like the Plan list, so the actions fill the card instead of floating as links
                VStack(spacing: 0) {
                    ForEach(Array(freeActions.enumerated()), id: \.element.id) { index, action in
                        Button {
                            action.handler()
                        } label: {
                            HStack(spacing: Spacing.smd) {
                                Image(systemName: action.systemImage)
                                    .font(.system(size: IconSize.discGlyph, weight: .bold))
                                    .foregroundColor(QuitTheme.cocoa)
                                    .frame(width: IconSize.disc, height: IconSize.disc)
                                    .background(QuitTheme.peachSoft, in: Circle())
                                    .accessibilityHidden(true)
                                Text(action.title)
                                    .font(.quitHeadline)
                                    .foregroundColor(QuitTheme.ink)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(QuitTheme.faint)
                                    .accessibilityHidden(true)
                            }
                            .frame(maxWidth: .infinity, minHeight: 60)
                            .contentShape(Rectangle())
                            .overlay(alignment: .bottom) {
                                if index < freeActions.count - 1 { QuitTheme.line.frame(height: 1) }
                            }
                        }
                        .buttonStyle(PressFeedbackButtonStyle())
                        .accessibilityIdentifier(
                            "free-\(feature.rawValue)-\(action.id)-button"
                        )
                    }
                }
                .padding(.top, Spacing.xs)
            }
            .quietCard()
        }
    }
}

struct FreeSupportAction: Identifiable {
    let id: String
    let title: String
    var systemImage = "arrow.right"
    let handler: () -> Void
}

struct FreeRescueFallbackView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: TeoPateoStore
    @State private var showsPremium = false

    var body: some View {
        CravingActionsView(close: { dismiss() }, checkIn: {
            store.selectedTab = .checkIn
            dismiss()
        }, premium: {
            showsPremium = true
        })
        .sheet(isPresented: $showsPremium) { PremiumPaywallView(feature: .fullRescue) }
    }
}
