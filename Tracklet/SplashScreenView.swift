//
//  SplashScreenView.swift
//  Tracklet
//

import SwiftUI

private struct TrendMarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        path.move(to: CGPoint(x: w * 0.08, y: h * 0.78))
        path.addLine(to: CGPoint(x: w * 0.38, y: h * 0.48))
        path.addLine(to: CGPoint(x: w * 0.58, y: h * 0.62))
        path.addLine(to: CGPoint(x: w * 0.92, y: h * 0.22))
        return path
    }
}

struct SplashScreenView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var autoExit: Bool = true
    var onFinish: () -> Void

    private let brandLetters = Array("Tracklet")

    @State private var badgeVisible = false
    @State private var pulse1Active = false
    @State private var pulse2Active = false
    @State private var guidesVisible = false
    @State private var lineProgress: CGFloat = 0
    @State private var peakDotVisible = false
    @State private var sheenOffset: CGFloat = -110
    @State private var revealedLetters = 0
    @State private var accentExpanded = false
    @State private var subtitleVisible = false
    @State private var exiting = false

    var body: some View {
        ZStack {
            Color.Background
                .ignoresSafeArea()

            VStack(spacing: 22) {
                emblemView

                VStack(spacing: 10) {
                    HStack(spacing: 0) {
                        ForEach(Array(brandLetters.enumerated()), id: \.offset) { index, letter in
                            let visible = index < revealedLetters
                            Text(String(letter))
                                .font(.system(size: 34, weight: .bold, design: .rounded))
                                .foregroundStyle(.primary)
                                .offset(y: visible ? 0 : 14)
                                .scaleEffect(visible ? 1 : 0.85)
                                .opacity(visible ? 1 : 0)
                        }
                    }

                    Capsule()
                        .fill(Color.Icon)
                        .frame(width: 44, height: 3)
                        .scaleEffect(x: accentExpanded ? 1 : 0, y: 1)
                        .opacity(accentExpanded ? 1 : 0)

                    Text("Personal Expense Tracker")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .offset(y: subtitleVisible ? 0 : 8)
                        .opacity(subtitleVisible ? 1 : 0)
                }
            }
            .scaleEffect(exiting ? 1.06 : 1)
            .opacity(exiting ? 0 : 1)
        }
        .task {
            await runChoreography()
        }
    }

    private var emblemView: some View {
        ZStack {
            Circle()
                .stroke(Color.Icon, lineWidth: 2)
                .frame(width: 84, height: 84)
                .scaleEffect(pulse1Active ? 2.15 : 0.75)
                .opacity(pulse1Active ? 0 : (badgeVisible ? 0.42 : 0))

            Circle()
                .stroke(Color.Icon, lineWidth: 2)
                .frame(width: 84, height: 84)
                .scaleEffect(pulse2Active ? 2.7 : 0.75)
                .opacity(pulse2Active ? 0 : (badgeVisible ? 0.34 : 0))

            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.Icon)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Color.white.opacity(0.18), lineWidth: 1)
                    )

                VStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { _ in
                        Rectangle()
                            .fill(Color.white.opacity(0.22))
                            .frame(height: 1)
                    }
                }
                .padding(.horizontal, 16)
                .opacity(guidesVisible ? 1 : 0)

                GeometryReader { geo in
                    ZStack {
                        TrendMarkShape()
                            .trim(from: 0, to: lineProgress)
                            .stroke(
                                Color.white,
                                style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                            )

                        Circle()
                            .fill(Color.white)
                            .frame(width: 8, height: 8)
                            .scaleEffect(peakDotVisible ? 1 : 0)
                            .position(
                                x: geo.size.width * 0.92,
                                y: geo.size.height * 0.22
                            )
                    }
                }
                .frame(width: 48, height: 38)

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, Color.white.opacity(0.28), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 34, height: 130)
                    .rotationEffect(.degrees(22))
                    .offset(x: sheenOffset)
            }
            .frame(width: 84, height: 84)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: Color.Icon.opacity(badgeVisible ? 0.28 : 0), radius: 16, x: 0, y: 8)
            .scaleEffect(badgeVisible ? 1 : 0.45)
            .rotationEffect(.degrees(badgeVisible ? 0 : -14))
            .opacity(badgeVisible ? 1 : 0)
        }
    }

    @MainActor
    private func runChoreography() async {
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.2)) {
                badgeVisible = true
                guidesVisible = true
                lineProgress = 1
                peakDotVisible = true
                revealedLetters = brandLetters.count
                accentExpanded = true
                subtitleVisible = true
            }
            guard autoExit else { return }
            try? await Task.sleep(for: .milliseconds(600))
            if !Task.isCancelled {
                onFinish()
            }
            return
        }

        // Stage 1: Emblem spring entrance and first pulse ring.
        withAnimation(.spring(response: 0.52, dampingFraction: 0.62)) {
            badgeVisible = true
        }
        withAnimation(.easeOut(duration: 0.85)) {
            pulse1Active = true
        }

        try? await Task.sleep(for: .milliseconds(140))
        withAnimation(.easeOut(duration: 0.95)) {
            pulse2Active = true
        }

        // Stage 2: Ledger guides and rising chart line.
        try? await Task.sleep(for: .milliseconds(60))
        withAnimation(.easeOut(duration: 0.25)) {
            guidesVisible = true
        }
        withAnimation(.easeInOut(duration: 0.56)) {
            lineProgress = 1
        }

        // Stage 3: Staggered brand wordmark reveal.
        try? await Task.sleep(for: .milliseconds(280))
        for count in 1...brandLetters.count {
            if Task.isCancelled { return }
            withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) {
                revealedLetters = count
            }
            if count == 4 {
                withAnimation(.easeInOut(duration: 0.48)) {
                    sheenOffset = 110
                }
            }
            if count == 5 {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.55)) {
                    peakDotVisible = true
                }
            }
            try? await Task.sleep(for: .milliseconds(35))
        }

        withAnimation(.easeOut(duration: 0.28)) {
            accentExpanded = true
        }

        try? await Task.sleep(for: .milliseconds(80))
        withAnimation(.easeOut(duration: 0.28)) {
            subtitleVisible = true
        }

        // Hold briefly before handing off to the app.
        guard autoExit else { return }
        try? await Task.sleep(for: .milliseconds(600))
        if Task.isCancelled { return }

        withAnimation(.easeIn(duration: 0.22)) {
            exiting = true
        }
        try? await Task.sleep(for: .milliseconds(220))
        if !Task.isCancelled {
            onFinish()
        }
    }
}

#Preview {
    SplashScreenView(autoExit: false, onFinish: {})
}
