import Foundation

public struct RenderPacingDecision: Equatable, Sendable {
    public let isPaused: Bool
    public let preferredFramesPerSecond: Int
    public let isContinuous: Bool

    public init(isPaused: Bool, preferredFramesPerSecond: Int, isContinuous: Bool) {
        self.isPaused = isPaused
        self.preferredFramesPerSecond = preferredFramesPerSecond
        self.isContinuous = isContinuous
    }
}

public enum RenderPacingPolicy {
    public static let fastAnimationFPS = 30
    public static let precipitationMotionFPS = 15
    public static let ambientMotionFPS = 10
    public static let backdropRefreshInterval: Double = 0.33
    private static let halfResolutionPixelThreshold = 2_200_000

    /// Evaluates Metal view pacing for a single display surface.
    /// Precipitation never overrides `ambientMotion == false`; continuous frames only run
    /// during active scrubbing/demo or when the user explicitly enabled ambient motion on AC power.
    public static func evaluate(
        isActive: Bool,
        isScreenAsleep: Bool,
        isSurfaceVisible: Bool,
        isOnBattery: Bool,
        ambientMotion: Bool,
        hasPrecipitation: Bool,
        isAnimatingFast: Bool
    ) -> RenderPacingDecision {
        guard isActive && !isScreenAsleep && isSurfaceVisible else {
            return RenderPacingDecision(
                isPaused: true,
                preferredFramesPerSecond: ambientMotionFPS,
                isContinuous: false
            )
        }

        if isAnimatingFast {
            return RenderPacingDecision(
                isPaused: false,
                preferredFramesPerSecond: fastAnimationFPS,
                isContinuous: true
            )
        }

        if ambientMotion && !isOnBattery {
            let fps = hasPrecipitation ? precipitationMotionFPS : ambientMotionFPS
            return RenderPacingDecision(
                isPaused: false,
                preferredFramesPerSecond: fps,
                isContinuous: true
            )
        }

        return RenderPacingDecision(
            isPaused: true,
            preferredFramesPerSecond: ambientMotionFPS,
            isContinuous: false
        )
    }

    /// Computes offscreen sky/cloud backdrop size: half linear resolution (1/4 pixels)
    /// for >1080p HiDPI/4K displays while keeping crisp 4K stars, moon & precipitation at full resolution.
    public static func backdropPixelSize(drawableWidth: Int, drawableHeight: Int) -> (width: Int, height: Int) {
        let w = max(1, drawableWidth)
        let h = max(1, drawableHeight)
        if w * h > halfResolutionPixelThreshold {
            return (max(1, (w + 1) / 2), max(1, (h + 1) / 2))
        }
        return (w, h)
    }

    /// During continuous animation, only refresh the cached backdrop when drifting clouds are actually visible.
    public static func shouldRefreshAnimatedBackdrop(
        style: SkyStyle,
        weatherCloud: Double,
        sunElevationDegrees: Double,
        elapsedSinceLastRender: Double,
        refreshInterval: Double = backdropRefreshInterval
    ) -> Bool {
        let effectiveClouds = max(style == .cirrus ? 1.0 : 0.0, weatherCloud * 0.85)
        guard effectiveClouds > 0.005 else { return false }
        let t = max(0.0, min(1.0, (sunElevationDegrees + 5.0) / 15.0))
        let dayLit = t * t * (3.0 - 2.0 * t)
        let nightCloudAllow = weatherCloud > 0.4 ? 0.14 : 0.0
        let cloudVis = max(dayLit, nightCloudAllow)
        guard cloudVis > 0.005 else { return false }
        return elapsedSinceLastRender >= refreshInterval
    }
}
