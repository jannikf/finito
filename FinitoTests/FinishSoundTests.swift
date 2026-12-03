import XCTest
@testable import Finito

/// The finishing sounds are drawn in code: each must come out short, unclipped and not silent.
final class FinishSoundTests: XCTestCase {
    func testEverySoundIsShortAndClean() throws {
        for sound in FinishSound.allCases {
            let data = sound.wav()
            XCTAssertEqual(String(decoding: data.prefix(4), as: UTF8.self), "RIFF", sound.rawValue)
            let samples = data.dropFirst(44).withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
            let seconds = Double(samples.count) / 44_100
            XCTAssertLessThan(seconds, 1.0, "\(sound.rawValue) should be over quickly")
            let peak = samples.map { abs(Int($0)) }.max() ?? 0
            XCTAssertGreaterThan(peak, Int(Int16.max) / 5, "\(sound.rawValue) should be audible")
            XCTAssertLessThan(peak, Int(Int16.max), "\(sound.rawValue) should not clip")
            if let folder = ProcessInfo.processInfo.environment["FINITO_SOUND_EXPORT"] {
                try data.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(sound.rawValue).wav"))
            }
        }
    }
}
