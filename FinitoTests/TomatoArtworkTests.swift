import XCTest
import UIKit
@testable import Finito

@MainActor
final class TomatoArtworkTests: XCTestCase {
    func testEveryDecayFrameIsPackagedInTheApp() {
        for stage in 1...SwipeTomato.frameCount {
            let name = String(format: "TomatoDecay%02d", stage)
            XCTAssertNotNil(UIImage(named: name), "Missing packaged illustration: \(name)")
        }
    }
}
