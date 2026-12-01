//
//  SecurityManager.swift
//  Tracklet
//

import Foundation
import LocalAuthentication
import SwiftUI

final class SecurityManager: ObservableObject {
    @AppStorage("isAppLockEnabled") var isAppLockEnabled: Bool = false
    @AppStorage("hideBalances") var hideBalances: Bool = false

    @Published var isUnlocked: Bool = true
    @Published var authError: String?

    private var isAuthenticating = false

    init() {
        isUnlocked = !UserDefaults.standard.bool(forKey: "isAppLockEnabled")
    }

    var biometryName: String {
        let context = LAContext()
        var error: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        switch context.biometryType {
        case .faceID:
            return "Face ID"
        case .touchID:
            return "Touch ID"
        case .opticID:
            return "Optic ID"
        default:
            return "Device Passcode"
        }
    }

    func lockIfNeeded() {
        guard isAppLockEnabled else { return }
        isUnlocked = false
    }

    func authenticate(reason: String = "Unlock Tracklet to view your transactions.", onSuccess: (() -> Void)? = nil) {
        guard !isAuthenticating else { return }
        isAuthenticating = true
        authError = nil

        let context = LAContext()
        var policyError: NSError?

        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &policyError) else {
            DispatchQueue.main.async {
                self.isAuthenticating = false
                self.authError = policyError?.localizedDescription ?? "Device authentication is unavailable."
            }
            return
        }

        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, error in
            DispatchQueue.main.async {
                self.isAuthenticating = false
                if success {
                    self.isUnlocked = true
                    self.authError = nil
                    onSuccess?()
                } else {
                    self.authError = error?.localizedDescription ?? "Authentication failed."
                }
            }
        }
    }

    func formattedCurrency(_ amount: Double) -> String {
        if hideBalances {
            return "Rp ••••••"
        }
        return amount.formatted(.currency(code: "IDR"))
    }
}

struct LockScreenView: View {
    @EnvironmentObject var securityManager: SecurityManager

    var body: some View {
        ZStack {
            Color.Background
                .ignoresSafeArea()

            VStack(spacing: 20) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(Color.Icon)

                Text("Tracklet is Locked")
                    .font(.title2.bold())

                Text("Authenticate with \(securityManager.biometryName) to access your records.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                if let authError = securityManager.authError {
                    Text(authError)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                Button {
                    securityManager.authenticate()
                } label: {
                    Label("Unlock with \(securityManager.biometryName)", systemImage: "faceid")
                        .font(.headline)
                        .frame(maxWidth: 260, minHeight: 44)
                        .foregroundStyle(.white)
                        .background(Color.Icon)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .padding(.top, 8)
            }
            .padding()
        }
    }
}
