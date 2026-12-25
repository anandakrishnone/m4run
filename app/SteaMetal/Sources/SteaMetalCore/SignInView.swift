import SwiftUI

/// Locked Pure Center Sign-In screen (Beat 1) with Liquid Ceramic QR,
/// short architectural "or" rules, Apple Grouped credentials container,
/// 60fps Tuck Lid eye toggle, damped harmonic Spring Shake error feedback,
/// and quiet bottom-right parallel setup rail ending in Ring Draw + Thugalgal dissolve.
public struct SignInView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    @Binding public var accountName: String
    @Binding public var password: String
    public let isPasswordVisible: Bool
    public let errorMessage: String?
    public let shakeProgress: CGFloat
    public let setupSample: SetupCurveSample
    public let railPhase: BackgroundRailPhase
    public let thugalgalParticles: [ThugalgalParticle]
    public let dissolveStartTime: Date?
    public let onTogglePasswordVisibility: () -> Void
    public let onQRScan: () -> Void
    public let onSubmit: () -> Void
    public let onBackToWelcome: (() -> Void)?

    @FocusState private var focusedField: Field?
    @State private var ringDrawProgress: CGFloat = 0
    @State private var tickDrawProgress: CGFloat = 0

    private enum Field: Hashable {
        case account
        case password
    }

    public init(
        accountName: Binding<String>,
        password: Binding<String>,
        isPasswordVisible: Bool = false,
        errorMessage: String? = nil,
        shakeProgress: CGFloat = 0,
        setupSample: SetupCurveSample,
        railPhase: BackgroundRailPhase,
        thugalgalParticles: [ThugalgalParticle] = ThugalgalSimulation.sampleParticles(),
        dissolveStartTime: Date? = nil,
        onTogglePasswordVisibility: @escaping () -> Void,
        onQRScan: @escaping () -> Void,
        onSubmit: @escaping () -> Void,
        onBackToWelcome: (() -> Void)? = nil
    ) {
        self._accountName = accountName
        self._password = password
        self.isPasswordVisible = isPasswordVisible
        self.errorMessage = errorMessage
        self.shakeProgress = shakeProgress
        self.setupSample = setupSample
        self.railPhase = railPhase
        self.thugalgalParticles = thugalgalParticles
        self.dissolveStartTime = dissolveStartTime
        self.onTogglePasswordVisibility = onTogglePasswordVisibility
        self.onQRScan = onQRScan
        self.onSubmit = onSubmit
        self.onBackToWelcome = onBackToWelcome
    }

    private var hasError: Bool {
        errorMessage != nil
    }

    private var isFieldGroupFocused: Bool {
        focusedField != nil
    }

    public var body: some View {
        ZStack {
            theme.canvasBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 24)

                VStack(spacing: 0) {
                    Text("Sign in with Steam.")
                        .font(.system(size: 34, weight: .semibold))
                        .tracking(-1.29)
                        .foregroundStyle(theme.primaryInk)
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 24)

                    LiquidCeramicQRView(
                        size: 176,
                        showCaption: true,
                        onTap: onQRScan
                    )

                    // Short architectural 44pt hairline rules flanking "or"
                    HStack(spacing: 14) {
                        Capsule()
                            .fill(theme.shortRule)
                            .frame(width: 44, height: 1)
                        Text("or")
                            .font(.system(size: 11, weight: .medium))
                            .tracking(0.44)
                            .foregroundStyle(theme.mutedInk.opacity(0.85))
                        Capsule()
                            .fill(theme.shortRule)
                            .frame(width: 44, height: 1)
                    }
                    .frame(height: 36)
                    .padding(.vertical, 4)

                    // Apple Grouped unified credentials container + damped Spring Shake
                    groupedCredentialsBox
                        .modifier(SpringShakeEffect(progress: shakeProgress))

                    // Smooth unfolding error caption
                    if let errorMessage {
                        Text(errorMessage)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(theme.errorInk)
                            .multilineTextAlignment(.center)
                            .padding(.top, 10)
                            .transition(
                                .asymmetric(
                                    insertion: .opacity.combined(with: .offset(y: -4)),
                                    removal: .opacity
                                )
                            )
                    }

                    // Full-width solid flat Sign in pill (zero >, zero arrows, zero shadows)
                    Button(action: onSubmit) {
                        Text("Sign in")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.ctaForeground)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(theme.ctaBackground))
                    }
                    .buttonStyle(FlatTactileButtonStyle())
                    .padding(.top, 16)
                }
                .frame(maxWidth: 344)

                Spacer(minLength: 24)

                // Persistent Bottom Spatial Rail
                HStack(alignment: .bottom, spacing: 16) {
                    SpatialStepSegments(
                        activeIndex: 1,
                        onSelectWelcome: onBackToWelcome
                    )
                    .padding(.bottom, 4)

                    Spacer()

                    parallelSetupRail
                }
                .frame(minHeight: 44)
            }
            .frame(maxWidth: 1024)
            .padding(.horizontal, 56)
            .padding(.top, 36)
            .padding(.bottom, 36)
        }
        .animation(SteaMetalTheme.Motion.glide, value: hasError)
        .onChange(of: railPhase) { _, next in
            if next == .ringDraw {
                ringDrawProgress = 0
                tickDrawProgress = 0
                withAnimation(SteaMetalTheme.Motion.glide.delay(0.04)) {
                    ringDrawProgress = 1.0
                }
                withAnimation(SteaMetalTheme.Motion.glide.delay(0.165)) {
                    tickDrawProgress = 1.0
                }
            } else if next == .progress {
                ringDrawProgress = 0
                tickDrawProgress = 0
            }
        }
    }

    private var groupedCredentialsBox: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return VStack(spacing: 0) {
            accountRow
            Rectangle()
                .fill(theme.groupedSeparator)
                .frame(height: 1)
                .padding(.horizontal, 18)
            passwordRow
        }
        .background(
            shape.fill(
                theme.groupedBackground(isFocused: isFieldGroupFocused, isError: hasError)
            )
        )
        .overlay(
            shape.strokeBorder(
                theme.groupedHairline(isFocused: isFieldGroupFocused, isError: hasError),
                lineWidth: 1
            )
        )
        .animation(.easeInOut(duration: 0.22), value: isFieldGroupFocused)
        .animation(.easeInOut(duration: 0.22), value: hasError)
    }

    private var accountRow: some View {
        ZStack(alignment: .leading) {
            if isSnapshot {
                Text(accountName.isEmpty ? "Account name" : accountName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(accountName.isEmpty ? theme.placeholderInk : theme.primaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                if accountName.isEmpty {
                    Text("Account name")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(theme.placeholderInk)
                        .allowsHitTesting(false)
                }
                TextField("", text: $accountName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(theme.primaryInk)
                    .focused($focusedField, equals: .account)
                    .onSubmit {
                        focusedField = .password
                    }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
        .frame(height: 50)
    }

    private var passwordRow: some View {
        let eyeOpacity: Double = password.isEmpty ? 0.44 : 0.78
        return HStack(spacing: 8) {
            ZStack(alignment: .leading) {
                if isSnapshot {
                    let display: String = {
                        if password.isEmpty { return "Password" }
                        return isPasswordVisible ? password : String(repeating: "\u{2022}", count: password.count)
                    }()
                    Text(display)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(password.isEmpty ? theme.placeholderInk : theme.primaryInk)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    if password.isEmpty {
                        Text("Password")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(theme.placeholderInk)
                            .allowsHitTesting(false)
                    }
                    Group {
                        if isPasswordVisible {
                            TextField("", text: $password)
                        } else {
                            SecureField("", text: $password)
                        }
                    }
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(theme.primaryInk)
                    .focused($focusedField, equals: .password)
                    .onSubmit(onSubmit)
                }
            }

            Button(action: onTogglePasswordVisibility) {
                TuckLidEyeView(
                    openness: isPasswordVisible ? 1.0 : 0.0,
                    size: 18,
                    color: theme.primaryInk.opacity(eyeOpacity)
                )
                .animation(SteaMetalTheme.Motion.eyeMorph, value: isPasswordVisible)
                .frame(width: 30, height: 30)
                .contentShape(Circle())
            }
            .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.86))
            .accessibilityLabel("Toggle password visibility")
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .frame(height: 50)
    }

    @ViewBuilder
    private var parallelSetupRail: some View {
        ZStack(alignment: .bottomTrailing) {
            switch railPhase {
            case .hidden, .dismissed:
                Color.clear
            case .progress:
                VStack(spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(setupSample.stage.rawValue)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(theme.mutedInk)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Text("\(Int(setupSample.percent.rounded()))%")
                            .font(.system(size: 12, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(theme.mutedInk)
                    }
                    HairlineProgressBar(
                        progress: setupSample.percent / 100.0,
                        isWorking: !setupSample.isDone,
                        height: 2
                    )
                }
                .frame(width: 256, height: 30)
                .transition(.opacity)

            case .ringDraw:
                RingDrawCheckmarkView(
                    ringProgress: isSnapshot ? 1.0 : ringDrawProgress,
                    tickProgress: isSnapshot ? 1.0 : tickDrawProgress,
                    color: theme.primaryInk
                )
                .frame(width: 24, height: 24)
                .padding(.bottom, 3)
                .transition(.opacity.combined(with: .scale(scale: 0.82)))

            case let .thugalgalDissolve(fixedElapsedMs):
                ThugalgalCanvasView(
                    particles: thugalgalParticles,
                    startTime: dissolveStartTime,
                    fixedElapsedMs: fixedElapsedMs
                )
                .offset(x: 28, y: 14)
            }
        }
        .frame(width: 256, height: 30, alignment: .bottomTrailing)
    }
}
