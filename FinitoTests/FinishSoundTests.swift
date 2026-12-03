import AVFoundation
import XCTest
@testable import Finito

/// Every finishing sound must be in the app, playable and over quickly.
final class FinishSoundTests: XCTestCase {
    func testEverySoundLoadsAndIsShort() throws {
        for sound in FinishSound.allCases {
            if sound.resource != nil {
                XCTAssertNotNil(sound.url, "\(sound.rawValue) should be bundled")
            }
            let player = try XCTUnwrap(sound.makePlayer(), "\(sound.rawValue) should load")
            XCTAssertGreaterThan(player.duration, 0.05, sound.rawValue)
            XCTAssertLessThan(player.duration, 1.5, "\(sound.rawValue) should be over quickly")
        }
    }
}
