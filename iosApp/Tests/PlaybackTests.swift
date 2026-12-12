import XCTest
import UIKit
import AVFoundation
@testable import iosApp

final class PlaybackTests: XCTestCase {
    // Files come from upstream's Media3 tests and are bundled only with XCTest.
    @MainActor
    func testLocalPlayer() async throws {
        let app = try XCTUnwrap(UIApplication.shared.delegate as? App)
        let player = app.player
        let manager = FileManager.default
        let folder = manager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let bundle = Bundle(for: PlaybackTests.self)
        for name in ["reverb_in", "reverb_ir"] {
            let source = try XCTUnwrap(bundle.url(forResource: name, withExtension: "wav"))
            let file = folder.appendingPathComponent(UUID().uuidString + ".wav")
            try manager.copyItem(at: source, to: file)
            defer {
                player.pause()
                player.replaceCurrentItem(with: nil)
                try? manager.removeItem(at: file)
            }
            app.start(id: file.lastPathComponent, title: name, artist: "")
            let item = try XCTUnwrap(player.currentItem)
            let progressed = expectation(description: "AVPlayer advanced on " + name)
            let token = player.addBoundaryTimeObserver(
                forTimes: [NSValue(time: CMTime(seconds: 0.1, preferredTimescale: 600))],
                queue: .main
            ) {
                player.pause()
                progressed.fulfill()
            }
            await fulfillment(of: [progressed], timeout: 20)
            player.removeTimeObserver(token)
            XCTAssertEqual(item.status, .readyToPlay)
            XCTAssertEqual(player.rate, 0)
            XCTAssertGreaterThan(item.duration.seconds, 0.3)
            app.seek(seconds: 0)
            for _ in 0..<100 {
                if item.currentTime().seconds < 0.05 { break }
                try await Task.sleep(nanoseconds: 20_000_000)
            }
            XCTAssertEqual(item.currentTime().seconds, 0, accuracy: 0.05)
            let ended = expectation(forNotification: .AVPlayerItemDidPlayToEndTime, object: item)
            app.toggle()
            await fulfillment(of: [ended], timeout: 20)
        }
    }
}
