import SwiftUI

/// Locked Spatial Early Sign-In Progress screen (Beat 2).
/// Shown ONLY when the user finishes Steam sign-in before the 17.1s parallel setup completes.
/// Monumental 96pt tabular percentage on the left, right-aligned live running process + remaining meta,
/// full-width crisp 2pt flat hairline bar, zero numbering, zero "Signed in to Steam" badge.
public struct EarlyProgressView: View {
    @Environment(\.steametalTheme) private var theme

    public let sample: SetupCurveSample

    public init(sample: SetupCurveSample) {
        self.sample = sample
    }

    public var body: some View {
        ZStack {
            theme.canvasBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 40)

                VStack(spacing: 32) {
                    HStack(alignment: .bottom, spacing: 24) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(sample.formattedPercentTwoDigits)
                                .font(.system(size: 96, weight: .semibold))
                                .tracking(-5.28)
                                .monospacedDigit()
                                .foregroundStyle(theme.primaryInk)
                            Text("%")
                                .font(.system(size: 32, weight: .medium))
                                .tracking(-0.96)
                                .foregroundStyle(theme.mutedInk)
                        }

                        Spacer(minLength: 16)

                        VStack(alignment: .trailing, spacing: 6) {
                            Text(sample.stage.rawValue)
                                .font(.system(size: 19, weight: .medium))
                                .foregroundStyle(theme.primaryInk)
                                .id(sample.stage.rawValue)
                                .transition(
                                    .asymmetric(
                                        insertion: .opacity.combined(with: .offset(y: 5)),
                                        removal: .opacity
                                    )
                                )
                                .animation(SteaMetalTheme.Motion.glide, value: sample.stage.rawValue)

                            Text(sample.metaText)
                                .font(.system(size: 12, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(theme.mutedInk)
                        }
                        .padding(.bottom, 10)
                    }

                    HairlineProgressBar(
                        progress: sample.percent / 100.0,
                        isWorking: !sample.isDone,
                        height: 2
                    )
                }
                .frame(maxWidth: .infinity)

                Spacer(minLength: 40)

                HStack(alignment: .bottom) {
                    SpatialStepSegments(activeIndex: 1)
                    Spacer()
                }
                .frame(minHeight: 44)
            }
            .frame(maxWidth: 1024)
            .padding(.horizontal, 56)
            .padding(.top, 44)
            .padding(.bottom, 36)
        }
    }
}
