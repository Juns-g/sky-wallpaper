import SkyCore
import XCTest

final class RenderPacingTests: XCTestCase {
    func testPrecipitationDoesNotOverrideAmbientMotionOff() {
        let decision = RenderPacingPolicy.evaluate(
            isActive: true,
            isScreenAsleep: false,
            isSurfaceVisible: true,
            isOnBattery: false,
            ambientMotion: false,
            hasPrecipitation: true,
            isAnimatingFast: false
        )
        XCTAssertTrue(decision.isPaused)
        XCTAssertFalse(decision.isContinuous)
    }

    func testBatteryAlwaysPausesAmbientMotionEvenWithPrecipitation() {
        let decision = RenderPacingPolicy.evaluate(
            isActive: true,
            isScreenAsleep: false,
            isSurfaceVisible: true,
            isOnBattery: true,
            ambientMotion: true,
            hasPrecipitation: true,
            isAnimatingFast: false
        )
        XCTAssertTrue(decision.isPaused)
        XCTAssertFalse(decision.isContinuous)
    }

    func testAmbientMotionOnACUsesCleanDivisorFrameRates() {
        let rainDecision = RenderPacingPolicy.evaluate(
            isActive: true,
            isScreenAsleep: false,
            isSurfaceVisible: true,
            isOnBattery: false,
            ambientMotion: true,
            hasPrecipitation: true,
            isAnimatingFast: false
        )
        XCTAssertFalse(rainDecision.isPaused)
        XCTAssertEqual(rainDecision.preferredFramesPerSecond, RenderPacingPolicy.precipitationMotionFPS)
        XCTAssertEqual(60 % rainDecision.preferredFramesPerSecond, 0)
        XCTAssertEqual(120 % rainDecision.preferredFramesPerSecond, 0)

        let calmDecision = RenderPacingPolicy.evaluate(
            isActive: true,
            isScreenAsleep: false,
            isSurfaceVisible: true,
            isOnBattery: false,
            ambientMotion: true,
            hasPrecipitation: false,
            isAnimatingFast: false
        )
        XCTAssertFalse(calmDecision.isPaused)
        XCTAssertEqual(calmDecision.preferredFramesPerSecond, RenderPacingPolicy.ambientMotionFPS)
        XCTAssertEqual(60 % calmDecision.preferredFramesPerSecond, 0)
        XCTAssertEqual(120 % calmDecision.preferredFramesPerSecond, 0)
    }

    func testFastAnimationAndHiddenSurfaces() {
        let scrub = RenderPacingPolicy.evaluate(
            isActive: true,
            isScreenAsleep: false,
            isSurfaceVisible: true,
            isOnBattery: true,
            ambientMotion: false,
            hasPrecipitation: false,
            isAnimatingFast: true
        )
        XCTAssertFalse(scrub.isPaused)
        XCTAssertEqual(scrub.preferredFramesPerSecond, RenderPacingPolicy.fastAnimationFPS)

        let occluded = RenderPacingPolicy.evaluate(
            isActive: true,
            isScreenAsleep: false,
            isSurfaceVisible: false,
            isOnBattery: false,
            ambientMotion: true,
            hasPrecipitation: true,
            isAnimatingFast: true
        )
        XCTAssertTrue(occluded.isPaused)
        XCTAssertFalse(occluded.isContinuous)
    }

    func testBackdropScalingHalvesHiDPIDisplaysOnly() {
        let uhd = RenderPacingPolicy.backdropPixelSize(drawableWidth: 3840, drawableHeight: 2160)
        XCTAssertEqual(uhd.width, 1920)
        XCTAssertEqual(uhd.height, 1080)

        let retina = RenderPacingPolicy.backdropPixelSize(drawableWidth: 3024, drawableHeight: 1964)
        XCTAssertEqual(retina.width, 1512)
        XCTAssertEqual(retina.height, 982)

        let fhd = RenderPacingPolicy.backdropPixelSize(drawableWidth: 1920, drawableHeight: 1080)
        XCTAssertEqual(fhd.width, 1920)
        XCTAssertEqual(fhd.height, 1080)
    }

    func testAnimatedBackdropRefreshGating() {
        // Pure clear sky never refreshes backdrop during animation
        XCTAssertFalse(RenderPacingPolicy.shouldRefreshAnimatedBackdrop(
            style: .pure,
            weatherCloud: 0.0,
            sunElevationDegrees: 35.0,
            elapsedSinceLastRender: 10.0
        ))

        // Cirrus at deep night or below shader smoothstep threshold (-4.9°) with low weather cloud -> no refresh
        XCTAssertFalse(RenderPacingPolicy.shouldRefreshAnimatedBackdrop(
            style: .cirrus,
            weatherCloud: 0.1,
            sunElevationDegrees: -20.0,
            elapsedSinceLastRender: 10.0
        ))
        // Exact smoothstep(-5, 10, elev) > 0.005 boundary (~ -4.375°)
        XCTAssertFalse(RenderPacingPolicy.shouldRefreshAnimatedBackdrop(
            style: .cirrus,
            weatherCloud: 0.1,
            sunElevationDegrees: -4.38,
            elapsedSinceLastRender: 10.0
        ))
        XCTAssertTrue(RenderPacingPolicy.shouldRefreshAnimatedBackdrop(
            style: .cirrus,
            weatherCloud: 0.1,
            sunElevationDegrees: -4.37,
            elapsedSinceLastRender: 10.0
        ))

        // Daytime weather clouds refresh only after interval elapses
        XCTAssertFalse(RenderPacingPolicy.shouldRefreshAnimatedBackdrop(
            style: .pure,
            weatherCloud: 0.7,
            sunElevationDegrees: 15.0,
            elapsedSinceLastRender: 0.10
        ))
        XCTAssertTrue(RenderPacingPolicy.shouldRefreshAnimatedBackdrop(
            style: .pure,
            weatherCloud: 0.7,
            sunElevationDegrees: 15.0,
            elapsedSinceLastRender: 0.35
        ))
    }
}
