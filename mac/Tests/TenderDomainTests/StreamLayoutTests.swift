import TenderDomain
import XCTest

final class StreamLayoutTests: XCTestCase {
    private let unfolded = ViewerScreen(widthPixels: 2448, heightPixels: 1848, densityDpi: 420)
    private let cover = ViewerScreen(widthPixels: 1248, heightPixels: 1972, densityDpi: 420)
    private let builtIn = MainDisplay(
        id: DisplayID(1),
        frame: ScreenRect(x: 0, y: 0, width: 1512, height: 982),
        pixelSize: PixelSize(width: 3024, height: 1964)
    )

    func testDefaultTextKeepsHalfThePhonePixelsAsPoints() {
        XCTAssertEqual(
            GeometryPolicy.geometry(for: unfolded, textSize: .standard),
            DisplayGeometry(widthPoints: 1224, heightPoints: 924, scale: 2)
        )
        XCTAssertEqual(
            GeometryPolicy.geometry(for: cover, textSize: .standard),
            DisplayGeometry(widthPoints: 624, heightPoints: 986, scale: 2)
        )
    }

    func testLargerTextUsesFewerPoints() {
        XCTAssertEqual(
            GeometryPolicy.geometry(for: unfolded, textSize: .larger),
            DisplayGeometry(widthPoints: 979, heightPoints: 739, scale: 2)
        )
    }

    func testMoreSpaceUsesMorePoints() {
        XCTAssertEqual(
            GeometryPolicy.geometry(for: unfolded, textSize: .moreSpace),
            DisplayGeometry(widthPoints: 1632, heightPoints: 1232, scale: 2)
        )
    }

    func testLargerTextOnTheCoverScreenStopsAtTheSmallestHiDPIDisplay() {
        XCTAssertEqual(
            GeometryPolicy.geometry(for: cover, textSize: .larger),
            DisplayGeometry(widthPoints: 525, heightPoints: 829, scale: 2)
        )
        XCTAssertEqual(
            GeometryPolicy.geometry(for: ViewerScreen(widthPixels: 1972, heightPixels: 1248, densityDpi: 420), textSize: .larger),
            DisplayGeometry(widthPoints: 829, heightPoints: 525, scale: 2)
        )
    }

    func testSmallScreensGetMorePointsUntilHiDPIIsPossible() {
        let small = ViewerScreen(widthPixels: 1000, heightPixels: 1400, densityDpi: 320)

        XCTAssertEqual(
            GeometryPolicy.geometry(for: small, textSize: .standard),
            DisplayGeometry(widthPoints: 571, heightPoints: 800, scale: 2)
        )
    }

    func testEveryTextSizeStaysAtOrAboveTheSmallestHiDPIDisplay() {
        for screen in [unfolded, cover] {
            for textSize in TextSize.allCases {
                let geometry = GeometryPolicy.geometry(for: screen, textSize: textSize)
                XCTAssertGreaterThanOrEqual(min(geometry.widthPoints, geometry.heightPoints), GeometryPolicy.smallestShortSidePoints)
                XCTAssertGreaterThanOrEqual(max(geometry.widthPoints, geometry.heightPoints), GeometryPolicy.smallestLongSidePoints)
            }
        }
    }

    func testEmptyScreenDoesNotCrash() {
        XCTAssertEqual(
            GeometryPolicy.geometry(for: ViewerScreen(widthPixels: 0, heightPixels: 0, densityDpi: 0), textSize: .standard),
            DisplayGeometry(widthPoints: 525, heightPoints: 800, scale: 2)
        )
    }

    func testEveryTextSizeKeepsTheDisplayAtTwiceItsPoints() {
        for textSize in TextSize.allCases {
            XCTAssertEqual(GeometryPolicy.geometry(for: cover, textSize: textSize).scale, 2)
        }
    }

    func testExtendStreamsThePhonePixelsWhateverTheTextSize() {
        for textSize in TextSize.allCases {
            XCTAssertEqual(StreamLayout.extending(onto: unfolded, textSize: textSize).stream, PixelSize(width: 2448, height: 1848))
        }
    }

    func testExtendStreamHasEvenDimensions() {
        let odd = ViewerScreen(widthPixels: 2449, heightPixels: 1847, densityDpi: 420)

        XCTAssertEqual(StreamLayout.extending(onto: odd, textSize: .standard).stream, PixelSize(width: 2448, height: 1846))
    }

    func testMirrorFitsTheMainDisplayInsideALandscapePhone() {
        XCTAssertEqual(StreamLayout.mirroring(builtIn, onto: unfolded).stream, PixelSize(width: 2448, height: 1590))
    }

    func testMirrorFitsTheMainDisplayInsideAPortraitPhone() {
        let portrait = ViewerScreen(widthPixels: 1848, heightPixels: 2448, densityDpi: 420)

        XCTAssertEqual(StreamLayout.mirroring(builtIn, onto: portrait).stream, PixelSize(width: 1848, height: 1200))
        XCTAssertEqual(StreamLayout.mirroring(builtIn, onto: cover).stream, PixelSize(width: 1248, height: 810))
    }

    func testMirrorNeverStreamsMorePixelsThanTheMainDisplayHas() {
        let small = PixelSize(width: 1280, height: 800)

        XCTAssertEqual(small.fitted(inside: PixelSize(width: 2448, height: 1848)), small)
    }

    func testFittedSizeIsEvenAndInsideTheBounds() {
        let fitted = PixelSize(width: 1921, height: 1081).fitted(inside: PixelSize(width: 1001, height: 1001))

        XCTAssertEqual(fitted, PixelSize(width: 1000, height: 562))
    }

    func testMirrorLayoutKeepsTheMainDisplay() {
        guard case let .mirror(display, _) = StreamLayout.mirroring(builtIn, onto: unfolded) else {
            return XCTFail("expected a mirror layout")
        }
        XCTAssertEqual(display, builtIn)
    }

    func testEmptyDisplayFitsToNothing() {
        XCTAssertEqual(PixelSize(width: 0, height: 0).fitted(inside: PixelSize(width: 100, height: 100)), PixelSize(width: 0, height: 0))
    }
}
