import Foundation
import YouTubeKit

enum AudioResolver {
    static func sources(_ id: String) async -> [URL] {
        guard MusicCatalog.valid(id) else { return [] }
        let direct = (try? await MusicCatalog.streams(id)) ?? []
        if !direct.isEmpty || Task.isCancelled { return direct }
        // Resolve locally. Do not forward user queries to a third-party service.
        let source = YouTube(videoID: id, methods: [.local])
        do {
            let streams = try await source.streams
            let audio = streams.filter {
                $0.includesAudioTrack && !$0.includesVideoTrack &&
                $0.isNativelyPlayable && $0.mimeType.hasPrefix("audio/mp4") &&
                $0.url.scheme == "https" && $0.url.host?.hasSuffix(".googlevideo.com") == true
            }.sorted { ($0.bitrate ?? 0) > ($1.bitrate ?? 0) }
            guard let first = audio.first else { return [] }
            try await first.waitUntilAvailable()
            try Task.checkCancellation()
            return audio.map { $0.url }
        } catch { return [] }
    }
}
