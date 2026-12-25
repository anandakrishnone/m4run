import SwiftUI
import Observation

// MARK: - Application Onboarding & Flow State

public enum AppFlowBeat: Sendable, Equatable {
    case welcome
    case signIn
    case earlyProgress
    case connected
    case homePlaceholder
}

@MainActor
@Observable
public final class AppFlowModel {
    public var beat: AppFlowBeat = .welcome
    public var appearance: SteaMetalAppearance = .dark
    public var accountName: String = ""
    public var password: String = ""
    public var isPasswordVisible: Bool = false
    public var authState: SteamAuthState = .idle
    public var shakeProgress: CGFloat = 0

    public let setup: SetupCoordinator
    private let authService: any SteamAuthServicing
    private var watchSetupTask: Task<Void, Never>?
    private var transitionTask: Task<Void, Never>?

    public init(
        setup: SetupCoordinator? = nil,
        authService: any SteamAuthServicing = PreviewSteamAuthService(),
        initialBeat: AppFlowBeat = .welcome,
        appearance: SteaMetalAppearance = .dark
    ) {
        self.setup = setup ?? SetupCoordinator(
            executor: NativeM4RunExecutor.discoverExecutable().map { NativeM4RunExecutor(executableURL: $0) }
        )
        self.authService = authService
        self.beat = initialBeat
        self.appearance = appearance
    }

    public var theme: SteaMetalTheme {
        SteaMetalTheme(appearance: appearance)
    }

    public func toggleAppearance() {
        withAnimation(SteaMetalTheme.Motion.expand) {
            appearance = (appearance == .dark) ? .light : .dark
        }
    }

    public func replayFromWelcome() {
        watchSetupTask?.cancel()
        transitionTask?.cancel()
        setup.reset()
        authState = .idle
        shakeProgress = 0
        withAnimation(SteaMetalTheme.Motion.glide) {
            beat = .welcome
        }
    }

    public func beginParallelSignIn(runNativeProcess: Bool = false) {
        watchSetupTask?.cancel()
        transitionTask?.cancel()
        authState = .idle
        shakeProgress = 0
        setup.startParallelSetup(runNativeProcess: runNativeProcess)
        withAnimation(SteaMetalTheme.Motion.glide) {
            beat = .signIn
        }
    }

    public func clearCredentialsError() {
        if case .invalidCredentials = authState {
            authState = .idle
        }
    }

    public func togglePasswordVisibility() {
        withAnimation(SteaMetalTheme.Motion.eyeMorph) {
            isPasswordVisible.toggle()
        }
    }

    public func triggerInvalidCredentials(message: String = "Incorrect account name or password.") {
        authState = .invalidCredentials(message: message)
        shakeProgress = 0
        withAnimation(.linear(duration: SpringShakeMath.defaultDuration)) {
            shakeProgress = 1.0
        }
    }

    public func submitCredentials() {
        clearCredentialsError()
        let user = accountName
        let pass = password
        authState = .authenticating

        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let result = try await self.authService.signInWithCredentials(
                    accountName: user,
                    password: pass
                )
                self.completeAuthentication(accountName: result.accountName)
            } catch {
                self.triggerInvalidCredentials()
            }
        }
    }

    public func approveQRScan() {
        clearCredentialsError()
        completeAuthentication(accountName: accountName.isEmpty ? "Steam Player" : accountName)
    }

    private func completeAuthentication(accountName: String) {
        authState = .authenticated(accountName: accountName)
        if !setup.isComplete {
            withAnimation(SteaMetalTheme.Motion.glide) {
                beat = .earlyProgress
            }
            watchEarlyProgressCompletion()
        } else {
            withAnimation(SteaMetalTheme.Motion.glide) {
                beat = .connected
            }
            transitionTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(780))
                guard let self, !Task.isCancelled else { return }
                withAnimation(SteaMetalTheme.Motion.glide) {
                    self.beat = .homePlaceholder
                }
            }
        }
    }

    private func watchEarlyProgressCompletion() {
        watchSetupTask?.cancel()
        watchSetupTask = Task { @MainActor [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                if self.setup.isComplete {
                    try? await Task.sleep(for: .milliseconds(580))
                    guard !Task.isCancelled else { return }
                    withAnimation(SteaMetalTheme.Motion.glide) {
                        self.beat = .homePlaceholder
                    }
                    return
                }
                try? await Task.sleep(for: .milliseconds(40))
            }
        }
    }
}

// MARK: - Root Flow View

public struct RootFlowView: View {
    @Bindable public var model: AppFlowModel

    public init(model: AppFlowModel) {
        self.model = model
    }

    public var body: some View {
        ZStack {
            model.theme.canvasBackground
                .ignoresSafeArea()

            switch model.beat {
            case .welcome:
                WelcomeView {
                    model.beginParallelSignIn()
                }
                .transition(.opacity)

            case .signIn:
                SignInView(
                    accountName: Binding(
                        get: { model.accountName },
                        set: {
                            model.accountName = $0
                            model.clearCredentialsError()
                        }
                    ),
                    password: Binding(
                        get: { model.password },
                        set: {
                            model.password = $0
                            model.clearCredentialsError()
                        }
                    ),
                    isPasswordVisible: model.isPasswordVisible,
                    errorMessage: model.authState.errorMessage,
                    shakeProgress: model.shakeProgress,
                    setupSample: model.setup.sample,
                    railPhase: model.setup.railPhase,
                    thugalgalParticles: model.setup.thugalgalParticles,
                    dissolveStartTime: model.setup.dissolveStartTime,
                    onTogglePasswordVisibility: {
                        model.togglePasswordVisibility()
                    },
                    onQRScan: {
                        model.approveQRScan()
                    },
                    onSubmit: {
                        model.submitCredentials()
                    },
                    onBackToWelcome: {
                        model.replayFromWelcome()
                    }
                )
                .transition(.opacity)

            case .earlyProgress:
                EarlyProgressView(sample: model.setup.sample)
                    .transition(.opacity)

            case .connected:
                ConnectedBeatView()
                    .transition(.opacity)

            case .homePlaceholder:
                HomePlaceholderView(onReplay: {
                    model.replayFromWelcome()
                })
                .transition(.opacity)
            }
        }
        .environment(\.steametalTheme, model.theme)
        .preferredColorScheme(model.appearance == .dark ? .dark : .light)
    }
}

/// Serene flat Connected confirmation micro-beat shown when setup already finished before sign-in.
public struct ConnectedBeatView: View {
    @Environment(\.steametalTheme) private var theme
    @State private var tickProgress: CGFloat = 0

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            ZStack {
                Circle()
                    .stroke(theme.primaryInk.opacity(0.18), lineWidth: 1.5)
                    .frame(width: 41, height: 41)
                ConnectedCheckShape()
                    .trim(from: 0, to: tickProgress)
                    .stroke(
                        theme.primaryInk,
                        style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
                    )
                    .frame(width: 44, height: 44)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Connected.")
                    .font(.system(size: 52, weight: .semibold))
                    .tracking(-2.34)
                    .foregroundStyle(theme.primaryInk)
                Text("Opening your library")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(theme.mutedInk)
            }
            Spacer()
        }
        .frame(maxWidth: 1024, alignment: .leading)
        .padding(.horizontal, 56)
        .onAppear {
            withAnimation(SteaMetalTheme.Motion.glide.delay(0.12)) {
                tickProgress = 1.0
            }
        }
    }
}

private struct ConnectedCheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 44.0
        let sy = rect.height / 44.0
        var path = Path()
        path.move(to: CGPoint(x: 13.5 * sx, y: 22.5 * sy))
        path.addLine(to: CGPoint(x: 19.5 * sx, y: 28.5 * sy))
        path.addLine(to: CGPoint(x: 31.0 * sx, y: 16.5 * sy))
        return path
    }
}

/// Clean flat placeholder Home view until the Home screen design is locked.
public struct HomePlaceholderView: View {
    @Environment(\.steametalTheme) private var theme
    public let onReplay: () -> Void

    public init(onReplay: @escaping () -> Void) {
        self.onReplay = onReplay
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 12) {
                BrandIconView(size: 36)
                Text("SteaMetal")
                    .font(.system(size: 16, weight: .semibold))
                    .tracking(-0.32)
                    .foregroundStyle(theme.primaryInk)
                Spacer()
                Button(action: onReplay) {
                    Text("Replay Flow")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.primaryInk)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(theme.secondaryPillFill))
                }
                .buttonStyle(FlatTactileButtonStyle())
            }

            Spacer()

            VStack(alignment: .leading, spacing: 10) {
                Text("Library ready.")
                    .font(.system(size: 48, weight: .semibold))
                    .tracking(-2.1)
                    .foregroundStyle(theme.primaryInk)
                Text("Apple Silicon Metal environment initialized.")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(theme.mutedInk)
            }

            Spacer()
        }
        .frame(maxWidth: 1024, alignment: .leading)
        .padding(.horizontal, 56)
        .padding(.vertical, 36)
    }
}
