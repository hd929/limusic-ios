// Adapted from core/service/kotlinYtmusicScraper (Ytmusic.search/player,
// YouTube.FILTER_SONG and SearchPage). Anonymous requests only.
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct OnlineSong {
    let id: String
    let title: String
    let artist: String
    let image: URL?
}

enum MusicCatalog {
    typealias Object = [String: Any]
    static let origin = "https://music.youtube.com"
    static let version = "1.20260304.03.00"
    static func valid(_ id: String) -> Bool {
        id.utf8.count == 11 && id.range(of: "^[A-Za-z0-9_-]{11}$", options: .regularExpression) != nil
    }

    static func post(_ method: String, _ fields: Object, iphone: Bool = false) async throws -> Object {
        let server = iphone ? "https://www.youtube.com" : origin
        var request = URLRequest(url: URL(string: server + "/youtubei/v1/" + method + "?prettyPrint=false")!)
        request.httpMethod = "POST"
        request.timeoutInterval = method == "player" ? 4 : 12
        request.httpShouldHandleCookies = false
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(server, forHTTPHeaderField: "Origin")
        request.setValue(server + "/", forHTTPHeaderField: "Referer")
        request.setValue("67", forHTTPHeaderField: "X-YouTube-Client-Name")
        request.setValue(version, forHTTPHeaderField: "X-YouTube-Client-Version")
        var body = fields
        body["context"] = ["client": ["clientName": "WEB_REMIX", "clientVersion": version, "hl": "vi", "gl": "VN"]]
        if iphone {
            // The IOS client profile in the upstream YouTubeClient.kt. Only use
            // public media URLs returned with an OK playback status.
            let release = "19.45.4"
            request.setValue("5", forHTTPHeaderField: "X-YouTube-Client-Name")
            request.setValue(release, forHTTPHeaderField: "X-YouTube-Client-Version")
            body["context"] = ["client": ["clientName": "IOS", "clientVersion": release,
                "osName": "iPhone", "hl": "vi", "gl": "VN"]]
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let root = try JSONSerialization.jsonObject(with: data) as? Object else {
            throw URLError(.badServerResponse)
        }
        return root
    }

    static func home() async throws -> [OnlineSong] {
        let response = try await post("browse", ["browseId": "FEmusic_home"])
        return try songs(response)
    }

    static func search(_ query: String) async throws -> [OnlineSong] {
        let root = try await post("search", ["query": query, "params": "EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D"])
        return try songs(root)
    }

    static func songs(_ root: Object) throws -> [OnlineSong] {
        guard let contents = root["contents"] as? Object else { throw URLError(.cannotParseResponse) }
        var songs = [OnlineSong]()
        var seen = Set<String>()
        func visit(_ value: Any) {
            guard songs.count < 30 else { return }
            if let list = value as? [Any] { list.forEach(visit); return }
            guard let obj = value as? Object else { return }
            // The Home feed also contains album/playlist cards. Only enqueue playable tracks.
            if let tile = obj["musicTwoRowItemRenderer"] as? Object {
                let endpoint = tile["navigationEndpoint"] as? Object
                let watch = endpoint?["watchEndpoint"] as? Object
                let heading = tile["title"] as? Object
                let label = heading?["runs"] as? [Object]
                guard let id = watch?["videoId"] as? String, valid(id),
                      let title = label?.first?["text"] as? String, !title.isEmpty,
                      seen.insert(id).inserted else { return }
                let subtitle = tile["subtitle"] as? Object
                let runs = subtitle?["runs"] as? [Object] ?? []
                let artist = runs.first { $0["navigationEndpoint"] != nil }?["text"] as? String ?? ""
                let thumb = tile["thumbnailRenderer"] as? Object
                let renderer = thumb?["musicThumbnailRenderer"] as? Object
                let group = renderer?["thumbnail"] as? Object
                let images = group?["thumbnails"] as? [Object]
                let image = (images?.last?["url"] as? String).flatMap { URL(string: $0) }
                songs.append(OnlineSong(id: id, title: title, artist: artist, image: image))
                return
            }
            guard let row = obj["musicResponsiveListItemRenderer"] as? Object else {
                obj.values.forEach(visit)
                return
            }
            let columns = (row["flexColumns"] as? [Object] ?? []).map { col -> [Object] in
                let renderer = col["musicResponsiveListItemFlexColumnRenderer"] as? Object
                let text = renderer?["text"] as? Object
                return text?["runs"] as? [Object] ?? []
            }
            guard let first = columns.first?.first, let title = first["text"] as? String, !title.isEmpty else { return }
            let nav = first["navigationEndpoint"] as? Object
            let watch = nav?["watchEndpoint"] as? Object
            let details = row["playlistItemData"] as? Object
            guard let id = (details?["videoId"] ?? watch?["videoId"]) as? String,
                  valid(id), seen.insert(id).inserted else { return }
            let artist = columns.dropFirst().first?.first?["text"] as? String ?? ""
            let thumb = row["thumbnail"] as? Object
            let renderer = thumb?["musicThumbnailRenderer"] as? Object
            let group = renderer?["thumbnail"] as? Object
            let images = group?["thumbnails"] as? [Object]
            let image = (images?.last?["url"] as? String).flatMap { URL(string: $0) }
            songs.append(OnlineSong(id: id, title: title, artist: artist, image: image))
        }
        visit(contents)
        return songs
    }

    static func streams(_ id: String) async throws -> [URL] {
        guard valid(id) else { return [] }
        let root = try await post("player", ["videoId": id])
        let urls = candidates(root)
        guard urls.isEmpty, !Task.isCancelled,
              let status = root["playabilityStatus"] as? Object,
              status["status"] as? String == "OK" else { return urls }
        let mobile = try await post("player", ["videoId": id], iphone: true)
        return candidates(mobile)
    }

    static func playable(_ root: Object) -> URL? { candidates(root).first }

    static func candidates(_ root: Object) -> [URL] {
        guard let status = root["playabilityStatus"] as? Object, status["status"] as? String == "OK",
              let data = root["streamingData"] as? Object else { return [] }
        var urls = [URL]()
        func trusted(_ value: Any?) -> URL? {
            guard let s = value as? String, let u = URL(string: s), u.scheme == "https",
                  u.host?.hasSuffix(".googlevideo.com") == true else { return nil }
            return u
        }
        let formats = (data["adaptiveFormats"] as? [Object] ?? []).sorted {
            ($0["bitrate"] as? Int ?? 0) > ($1["bitrate"] as? Int ?? 0)
        }
        for format in formats where (format["mimeType"] as? String)?.hasPrefix("audio/mp4") == true {
            if let url = trusted(format["url"]), !urls.contains(url) { urls.append(url) }
        }
        if let playlist = trusted(data["hlsManifestUrl"]), !urls.contains(playlist) { urls.insert(playlist, at: min(1, urls.count)) }
        // Progressive MP4 carries both tracks. Never use a video-only adaptive format.
        for format in data["formats"] as? [Object] ?? [] {
            guard let mime = format["mimeType"] as? String, mime.hasPrefix("video/mp4"),
                  mime.contains("mp4a"), let url = trusted(format["url"]) else { continue }
            if !urls.contains(url) { urls.append(url) }
        }
        return urls
    }
}
