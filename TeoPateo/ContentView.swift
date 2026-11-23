import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: TeoPateoStore
    @EnvironmentObject private var subscriptionStore: SubscriptionStore
    @State private var isEarnedMomentPresented = false

    /// The earned moment waits until no other full-screen flow or paywall is up.
    private var isEarnedMomentReady: Bool {
        !store.pendingEarnedMilestones.isEmpty
            && !store.isOnboardingPresented
            && !store.isCravingModePresented
            && !store.isFreeRescueFallbackPresented
            && subscriptionStore.paywallFeature == nil
            && !ProcessInfo.processInfo.arguments.contains("-teopateo-ui-quiet-milestones")
    }

    var body: some View {
        TabView(selection: $store.selectedTab) {
            TodayView()
                .tabItem {
                    Label("Today", systemImage: "house.fill")
                }
                .tag(AppTab.today)

            PlanView()
                .tabItem {
                    Label("Plan", systemImage: "calendar.badge.checkmark")
                }
                .tag(AppTab.plan)

            CheckInView()
                .tabItem {
                    Label("Check-in", systemImage: "checkmark")
                }
                .tag(AppTab.checkIn)

            InsightsView()
                .tabItem {
                    Label("Progress", systemImage: "chart.line.uptrend.xyaxis")
                }
                .tag(AppTab.progress)

            CoachView()
                .tabItem {
                    Label("Coach", systemImage: "bubble.left")
                }
                .tag(AppTab.coach)
        }
        .accentColor(QuitTheme.cocoa)
        .fullScreenCover(isPresented: $store.isOnboardingPresented) {
            OnboardingView()
                .environmentObject(store)
                .environmentObject(subscriptionStore)
        }
        .fullScreenCover(isPresented: $store.isCravingModePresented) {
            CravingModeView()
                .environmentObject(store)
        }
        .fullScreenCover(isPresented: $store.isFreeRescueFallbackPresented) {
            FreeRescueFallbackView()
                .environmentObject(store)
                .environmentObject(subscriptionStore)
        }
        .fullScreenCover(isPresented: $isEarnedMomentPresented, onDismiss: store.dismissEarnedMilestones) {
            MilestoneEarnedView(milestones: store.pendingEarnedMilestones) {
                isEarnedMomentPresented = false
            }
            .environmentObject(store)
        }
        .onChange(of: isEarnedMomentReady) { ready in
            guard ready else { return }
            // Let a closing cover finish its animation; SwiftUI drops a cover presented mid-dismissal.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                if isEarnedMomentReady { isEarnedMomentPresented = true }
            }
        }
        .sheet(item: paywallFeatureBinding) { feature in
            PremiumPaywallView(feature: feature)
                .environmentObject(subscriptionStore)
        }
        .onAppear {
            store.refreshNotificationAuthorization()
        }
        .onChange(of: subscriptionStore.isPremium) { isPremium in
            guard !isPremium, store.notificationSettings.riskyWindowEnabled else { return }
            store.setNotificationEnabled(.riskyWindow, isEnabled: false)
        }
    }

    private var paywallFeatureBinding: Binding<PremiumFeature?> {
        Binding(
            get: { subscriptionStore.paywallFeature },
            set: { feature in
                if feature == nil {
                    subscriptionStore.dismissPaywall()
                }
            }
        )
    }
}
