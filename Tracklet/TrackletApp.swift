//
//  TrackletApp.swift
//  Tracklet
//

import SwiftUI

@main
struct ExpenseTrackerApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var transactionListVM = TransactionListViewModel.shared
    @StateObject private var securityManager = SecurityManager()
    @StateObject private var preferences = AppPreferences()
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView()
                    .environmentObject(transactionListVM)
                    .environmentObject(securityManager)
                    .environmentObject(preferences)
                    .environment(\.locale, preferences.locale)
                    .blur(radius: securityManager.isAppLockEnabled && scenePhase != .active ? 14 : 0)

                if !showSplash && securityManager.isAppLockEnabled && !securityManager.isUnlocked {
                    LockScreenView()
                        .environmentObject(securityManager)
                        .environment(\.locale, preferences.locale)
                        .transition(.opacity)
                }

                if showSplash {
                    SplashScreenView {
                        withAnimation(.easeOut(duration: 0.3)) {
                            showSplash = false
                        }
                        if securityManager.isAppLockEnabled && !securityManager.isUnlocked {
                            securityManager.authenticate()
                        }
                    }
                    .transition(.opacity)
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                switch newPhase {
                case .background:
                    securityManager.lockIfNeeded()
                case .active:
                    if !showSplash && securityManager.isAppLockEnabled && !securityManager.isUnlocked {
                        securityManager.authenticate()
                    }
                default:
                    break
                }
            }
        }
    }
}
