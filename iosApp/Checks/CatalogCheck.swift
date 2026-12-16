import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@main struct CatalogCheck {
    static func main() async throws {
        let fixture = #"{"contents":{"musicShelfRenderer":{"contents":[{"musicResponsiveListItemRenderer":{"flexColumns":[{"musicResponsiveListItemFlexColumnRenderer":{"text":{"runs":[{"text":"Bài hát"}]}}},{"musicResponsiveListItemFlexColumnRenderer":{"text":{"runs":[{"text":"Nghệ sĩ"}]}}}],"playlistItemData":{"videoId":"abc12345678"}}}]}}}"#
        let root = try JSONSerialization.jsonObject(with: Data(fixture.utf8)) as! MusicCatalog.Object
        let rows = try MusicCatalog.songs(root)
        precondition(rows.count == 1 && rows[0].artist == "Nghệ sĩ" && rows[0].title == "Bài hát")
        precondition(!MusicCatalog.valid("../bad") && MusicCatalog.valid("abc12345678"))
        let stream: MusicCatalog.Object = ["playabilityStatus": ["status":"OK"], "streamingData": ["adaptiveFormats":[
            ["mimeType":"audio/mp4","url":"https://test.googlevideo.com/audio","bitrate":128000],
            ["mimeType":"audio/mp4","url":"https://example.com/bad","bitrate":256000]]]]
        precondition(MusicCatalog.playable(stream)?.lastPathComponent == "audio")
        precondition(MusicCatalog.playable(["playabilityStatus":["status":"ERROR"]]) == nil)
        let tile: MusicCatalog.Object = ["musicTwoRowItemRenderer": [
            "title": ["runs": [["text": "Bài hát"]]],
            "navigationEndpoint": ["watchEndpoint": ["videoId": "abc12345678"]]
        ]]
        let cards = try MusicCatalog.songs(["contents": ["items": [tile, tile]]])
        precondition(cards.count == 1 && cards[0].title == "Bài hát")
        let muxed: MusicCatalog.Object = ["playabilityStatus":["status":"OK"],"streamingData":["formats":[
            ["mimeType":"video/mp4; codecs=\"avc1\"","url":"https://test.googlevideo.com/silent"],
            ["mimeType":"video/mp4; codecs=\"avc1, mp4a.40.2\"","url":"https://test.googlevideo.com/withaudio"]]]]
        precondition(MusicCatalog.playable(muxed)?.lastPathComponent == "withaudio")
        let hls: MusicCatalog.Object = ["playabilityStatus":["status":"OK"],"streamingData":["hlsManifestUrl":"https://test.googlevideo.com/stream.m3u8"]]
        precondition(MusicCatalog.playable(hls)?.pathExtension == "m3u8")
        precondition(PlayerDocument.html("bad").isEmpty)
        try PlayerDocument.html("abc12345678").write(toFile: "/tmp/limusic-inline.html", atomically: true, encoding: .utf8)
        let variants: MusicCatalog.Object = ["playabilityStatus":["status":"OK"],
            "streamingData":["adaptiveFormats":[
                ["mimeType":"audio/mp4","url":"https://test.googlevideo.com/low","bitrate":64000],
                ["mimeType":"audio/mp4","url":"https://test.googlevideo.com/high","bitrate":128000],
                ["mimeType":"audio/mp4","url":"https://test.googlevideo.com/high","bitrate":128000]],
                "hlsManifestUrl":"https://test.googlevideo.com/playlist"]]
        precondition(MusicCatalog.candidates(variants).map { $0.lastPathComponent } == ["high","playlist","low"])
        precondition(MusicCatalog.candidates(["playabilityStatus":["status":"LOGIN_REQUIRED"],"streamingData":variants["streamingData"]!]).isEmpty)
        print("Catalog fixtures passed")
        do {
            let home = try await MusicCatalog.home()
            print("Live home count \(home.count)")
        } catch { print("Home fallback: \((error as NSError).code)") }
        do {
            let songs = try await MusicCatalog.search("V-Pop")
            print("Live search count \(songs.count)")
            guard let song = songs.first else { return }
            let embed = URL(string: "https://www.youtube.com/embed/\(song.id)?playsinline=1")!
            var embedRequest = URLRequest(url: embed)
            embedRequest.setValue("https://io.github.hd929.limusic/", forHTTPHeaderField: "Referer")
            let (page, embedResponse) = try await URLSession.shared.data(for: embedRequest)
            print("Embed HTTP \((embedResponse as? HTTPURLResponse)?.statusCode ?? 0), player markup: \(String(decoding: page, as: UTF8.self).contains("player"))")
            var direct: URL?
            var checked = 0
            for item in songs.prefix(3) {
                let sources = try await MusicCatalog.streams(item.id)
                checked += 1
                if let first = sources.first { direct = first; break }
            }
            print("Direct tracks checked \(checked)")
            guard let url = direct else {
                print("Direct URL unavailable, inline player required")
                return
            }
            var request = URLRequest(url: url)
            request.setValue("bytes=0-1023", forHTTPHeaderField:"Range")
            request.timeoutInterval = 15
            let (bytes, response) = try await URLSession.shared.data(for: request)
            print("Media HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0), \(bytes.count) bytes, \(response.mimeType ?? "unknown")")
        } catch { print("Live service unavailable: \((error as NSError).code)") }
    }
}