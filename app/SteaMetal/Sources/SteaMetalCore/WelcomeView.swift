import SwiftUI

/// Locked Spatial Type Welcome screen (Beat 0).
/// Pure round 44pt BrandIconView + SteaMetal wordmark directly above
/// "Your Steam library." / "Native to Apple Silicon." + solid flat Continue pill.
public struct WelcomeView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let onContinue: () -> Void
    @State private var appeared = false
    @State private var assemblyOffset: CGFloat = 0

    public init(onContinue: @escaping () -> Void) {
        self.onContinue = onContinue
    }

    public var body: some View {
        let show = isSnapshot || appeared

        ZStack {
            theme.canvasBackground
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 40)

                VStack(alignment: .leading, spacing: 30) {
                    VStack(alignment: .leading, spacing: 24) {
                        Button(action: triggerBrandAssembly) {
                            HStack(spacing: 14) {
                                BrandIconView(size: 44, assemblyOffset: assemblyOffset)
                                Text("SteaMetal")
                                    .font(.system(size: 19, weight: .semibold))
                                    .tracking(-0.48)
                                    .foregroundStyle(theme.primaryInk)
                            }
                        }
                        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.97))
                        .opacity(show ? 1 : 0)
                        .offset(y: show ? 0 : 14)

                        VStack(alignment: .leading, spacing: -2) {
                            Text("Your Steam library.")
                                .foregroundStyle(theme.primaryInk)
                            Text("Native to Apple Silicon.")
                                .foregroundStyle(theme.mutedInk)
                        }
                        .font(.system(size: 68, weight: .semibold))
                        .tracking(-3.06)
                        .lineSpacing(-4)
                        .opacity(show ? 1 : 0)
                        .offset(y: show ? 0 : 18)
                    }

                    Button(action: onContinue) {
                        Text("Continue")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.ctaForeground)
                            .padding(.horizontal, 32)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(theme.ctaBackground))
                    }
                    .buttonStyle(FlatTactileButtonStyle())
                    .padding(.top, 4)
                    .opacity(show ? 1 : 0)
                    .offset(y: show ? 0 : 14)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Spacer(minLength: 40)

                HStack(alignment: .bottom) {
                    SpatialStepSegments(activeIndex: 0)
                    Spacer()
                }
                .frame(minHeight: 44)
            }
            .frame(maxWidth: 1024)
            .padding(.horizontal, 56)
            .padding(.top, 44)
            .padding(.bottom, 36)
        }
        .onAppear {
            guard !isSnapshot else { return }
            withAnimation(SteaMetalTheme.Motion.glide) {
                appeared = true
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(160))
                triggerBrandAssembly()
            }
        }
    }

    private func triggerBrandAssembly() {
        withAnimation(SteaMetalTheme.Motion.tactile) {
            assemblyOffset = 1.0
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            withAnimation(SteaMetalTheme.Motion.assembly) {
                assemblyOffset = 0.0
            }
        }
    }
}
