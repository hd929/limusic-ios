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

    static func post(_ method: String, _ fields: Object, vision: Bool = false) async throws -> Object {
        let server = origin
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
        if vision {
            // Anonymous VISIONOS transport from the original Android resolver.
            request.setValue("101", forHTTPHeaderField: "X-YouTube-Client-Name")
            request.setValue("0.1", forHTTPHeaderField: "X-YouTube-Client-Version")
            request.setValue("1", forHTTPHeaderField: "X-Goog-Api-Format-Version")
            request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15", forHTTPHeaderField: "User-Agent")
            body["context"] = ["client": ["clientName": "VISIONOS", "clientVersion": "0.1",
                "osName": "visionOS", "osVersion": "1.3.21O771",
                "deviceMake": "Apple", "deviceModel": "RealityDevice14,1", "hl": "vi", "gl": "VN"]]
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
        let root = try await post("player", ["videoId": id], vision: true)
        guard (root["playabilityStatus"] as? Object)?["status"] as? String == "OK",
              let data = root["streamingData"] as? Object else { return [] }
        for url in candidates(root).prefix(2) {
            try Task.checkCancellation()
            let formats = data["adaptiveFormats"] as? [Object] ?? []
            let length = formats.first { $0["url"] as? String == url.absoluteString }?["contentLength"] as? String
            if await servesToEnd(url, length: length.flatMap { Int64($0) }) { return [url] }
        }
        try Task.checkCancellation()
        guard let master = mediaURL(data["hlsManifestUrl"] as? String, relativeTo: nil),
              let lines = await playlist(master),
              let rendition = audioRenditions(lines, relativeTo: master).first,
              let media = await playlist(rendition),
              media.contains(where: { $0.hasPrefix("#EXTINF:") }),
              let segment = media.last(where: { !$0.hasPrefix("#") }),
              let tail = mediaURL(segment, relativeTo: rendition),
              await servesToEnd(tail, length: nil) else { return [] }
        return [rendition]
    }

    private static func mediaURL(_ text: String?, relativeTo base: URL?) -> URL? {
        guard let text, let url = URL(string: text, relativeTo: base)?.absoluteURL,
              url.scheme == "https", url.host?.hasSuffix(".googlevideo.com") == true,
              url.user == nil, url.password == nil else { return nil }
        return url
    }

    static func audioRenditions(_ lines: [String], relativeTo master: URL) -> [URL] {
        // Only EXT-X-MEDIA audio renditions. STREAM-INF may multiplex video.
        lines.compactMap { line in
            guard line.hasPrefix("#EXT-X-MEDIA:"),
                  line.dropFirst("#EXT-X-MEDIA:".count).split(separator: ",").contains("TYPE=AUDIO"),
                  let start = line.range(of: "URI=\""),
                  let end = line[start.upperBound...].firstIndex(of: "\"") else { return nil }
            return mediaURL(String(line[start.upperBound..<end]), relativeTo: master)
        }
    }

    private static func playlist(_ url: URL) async -> [String]? {
        guard let (bytes, response) = try? await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 3)),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let text = String(data: bytes, encoding: .utf8), text.hasPrefix("#EXTM3U") else { return nil }
        return text.split(whereSeparator: \.isNewline).map(String.init)
    }

    private static func servesToEnd(_ url: URL, length: Int64?) async -> Bool {
        var request = URLRequest(url: url, timeoutInterval: 3)
        if let length, length > 0 {
            request.setValue("bytes=\(max(0, length - 256))-\(length - 1)", forHTTPHeaderField: "Range")
            request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        } else {
            request.httpMethod = "HEAD"
        }
        guard let (_, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse else { return false }
        return request.httpMethod == "HEAD" ? (200..<300).contains(http.statusCode) : http.statusCode == 206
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
        return urls
    }
}
