import Foundation
import AVFoundation

@main struct AudioProbe {
    @MainActor static func main() async throws {
        let songs = try await MusicCatalog.search("V-Pop")
        for (index, song) in songs.prefix(3).enumerated() {
            let urls = await AudioResolver.sources(song.id)
            print("Audio probe \(index + 1): \(urls.count) candidates")
            for url in urls.prefix(2) {
                let item = AVPlayerItem(url: url)
                let player = AVPlayer(playerItem: item)
                player.isMuted = true
                player.play()
                for _ in 0..<30 {
                    try await Task.sleep(nanoseconds: 400_000_000)
                    if item.status == .failed { break }
                    if player.currentTime().seconds > 2 {
                        player.pause()
                        let sound = try await item.asset.loadTracks(withMediaType: .audio)
                        let screen = try await item.asset.loadTracks(withMediaType: .video)
                        guard !sound.isEmpty && screen.isEmpty else { fatalError("Not audio only") }
                        print("Audio verified: AVPlayer advanced over 2s, audio only")
                        return
                    }
                }
                player.pause()
            }
        }
        print("::warning::No playable online audio on this runner")
    }
}
