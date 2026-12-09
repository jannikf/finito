import SwiftUI
import XCTest
@testable import Finito

@MainActor
final class DayCardTests: XCTestCase {
    func testTheDayCardDraws() throws {
        let renderer = ImageRenderer(content: DayCard(day: Date(), finished: 7, encores: 4))
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.cgImage)
        XCTAssertEqual(image.width, Int(DayCard.size.width * 2))
        XCTAssertNotNil(DayCard.image(day: Date(), finished: 1, encores: 0))
        // For a look at it: FINITO_CARD_OUT=1 writes it to the temporary folder.
        if ProcessInfo.processInfo.environment["FINITO_CARD_OUT"] != nil {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("day-card.png")
            if let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) {
                CGImageDestinationAddImage(dest, image, nil)
                CGImageDestinationFinalize(dest)
                print("DAYCARD", url.path)
            }
        }
    }
}
