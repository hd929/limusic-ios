import UIKit
import ImageIO
import UniformTypeIdentifiers
import AVFoundation
import MediaPlayer
import LiMusicKit

@main
final class App: UIResponder, UIApplicationDelegate, AudioHost, UIDocumentPickerDelegate {
    var window: UIWindow?
    private lazy var playbackHost = PlaybackHost()
    private var retryTrack: (String, String, String)?
    private lazy var library = LibraryController(host: self)
    let player = AVPlayer()
    private let session = AVAudioSession.sharedInstance()
    private let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private var clock: Any?
    private var observation: NSKeyValueObservation?
    private var resumeAfterInterruption = false
    private var requestedPlayback = false
    private var metadata: [String: Any] = [:]

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        self.window = window
        playbackHost.mount(library.screen())
        window.rootViewController = playbackHost
        window.makeKeyAndVisible()
        configureControls()
        clock = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 2),
                                               queue: .main) { [weak self] _ in self?.refresh(publish: false) }
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(failedToEnd), name: .AVPlayerItemFailedToPlayToEndTime, object: nil)
        center.addObserver(self, selector: #selector(end), name: .AVPlayerItemDidPlayToEndTime, object: nil)
        center.addObserver(self, selector: #selector(interruption), name: AVAudioSession.interruptionNotification, object: session)
        center.addObserver(self, selector: #selector(route), name: AVAudioSession.routeChangeNotification, object: session)
        Task { @MainActor in
            do {
                for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).sorted(by: { $0.path < $1.path }) {
                    await index(file)
                }
            } catch { library.report(message: "Không thể đọc thư viện.") }
        }
        return true
    }

    func pick() {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.audio], asCopy: true)
        picker.allowsMultipleSelection = true
        picker.delegate = self
        window?.rootViewController?.present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        Task { @MainActor in
            library.report(message: "")
            for url in urls {
                let target = folder.appendingPathComponent(url.lastPathComponent)
                do {
                    try await Task.detached(priority: .utility) {
                        try FileManager.default.copyItem(at: url, to: target)
                    }.value
                    await index(target)
                } catch { library.report(message: "Không thể thêm nhạc. Hãy kiểm tra dung lượng trống và tên tệp trùng.") }
            }
        }
    }

    private let artworkCache: NSCache<NSString, NSData> = {
        let cache = NSCache<NSString, NSData>()
        cache.totalCostLimit = 24 * 1024 * 1024
        return cache
    }()

    func localHour() -> Int32 { Int32(Calendar.current.component(.hour, from: Date())) }

    func artwork(id: String) -> String? {
        guard let data = artworkCache.object(forKey: id as NSString) else { return nil }
        return (data as Data).base64EncodedString()
    }

    private func index(_ url: URL) async {
        let asset = AVURLAsset(url: url)
        guard (try? await asset.load(.isPlayable)) == true else {
            library.report(message: "Tệp âm thanh không được hỗ trợ.")
            return
        }
        let tags = (try? await asset.load(.commonMetadata)) ?? []
        func read(_ key: AVMetadataKey) async -> String? {
            guard let tag = AVMetadataItem.metadataItems(from: tags, withKey: key, keySpace: .common).first else { return nil }
            return try? await tag.load(.stringValue)
        }
        let title = await read(.commonKeyTitle) ?? url.deletingPathExtension().lastPathComponent
        let artist = await read(.commonKeyArtist) ?? ""
        let album = await read(.commonKeyAlbumName) ?? ""
        if let tag = AVMetadataItem.metadataItems(from: tags, withKey: AVMetadataKey.commonKeyArtwork, keySpace: .common).first,
           let data = try? await tag.load(.dataValue) {
            let thumbnail = await Task.detached(priority: .utility) { () -> Data? in
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 640
                ]
                guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
                else { return nil }
                return UIImage(cgImage: image).jpegData(compressionQuality: 0.84)
            }.value
            if let thumbnail {
                artworkCache.setObject(thumbnail as NSData, forKey: url.lastPathComponent as NSString, cost: thumbnail.count)
            }
        }
        library.add(id: url.lastPathComponent, title: title, artist: artist, album: album)
    }

    private var searchJob: Task<Void, Never>?
    private var streamJob: Task<Void, Never>?
    private var startupDeadline: Task<Void, Never>?
    private var selectedVideo: String?
    private var alternatives = [URL]()
    private var waitingForStream = false
    func search(query: String, home: Bool) {
        searchJob?.cancel()
        guard !query.isEmpty else { return }
        searchJob = Task { @MainActor in
            do {
                let songs: [OnlineSong]
                if home {
                    let picks = (try? await MusicCatalog.home()) ?? []
                    try Task.checkCancellation()
                    if picks.isEmpty { songs = try await MusicCatalog.search("V-Pop") }
                    else { songs = picks }
                } else {
                    songs = try await MusicCatalog.search(query)
                }
                guard !Task.isCancelled else { return }
                for song in songs {
                    library.result(video: song.id, title: song.title, artist: song.artist)
                }
                library.finished(failed: false)
                for song in songs {
                    guard !Task.isCancelled else { return }
                    guard let url = song.image, url.scheme == "https", let domain = url.host,
                          domain.hasSuffix(".googleusercontent.com") || domain.hasSuffix(".ytimg.com") || domain.hasSuffix(".ggpht.com"),
                          let (bytes, _) = try? await URLSession.shared.data(from: url),
                          !Task.isCancelled, bytes.count < 2_000_000,
                          let thumb = UIImage(data: bytes)?.preparingThumbnail(of: CGSize(width: 480, height: 480)),
                          let jpeg = thumb.jpegData(compressionQuality: 0.85) else { continue }
                    let key = "yt:" + song.id
                    artworkCache.setObject(jpeg as NSData, forKey: key as NSString, cost: jpeg.count)
                    library.coverReady(key: key)
                }
            } catch {
                if !Task.isCancelled { library.finished(failed: true) }
            }
        }
    }

    private func fallback(_ id: String) {
        guard selectedVideo == id, playbackHost.inline == nil else { return }
        startupDeadline?.cancel()
        waitingForStream = false
        alternatives.removeAll()
        observation = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        requestedPlayback = false
        resumeAfterInterruption = false
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        library.update(active: false, elapsed: 0, length: 0)
        library.loading(active: false)
        library.inlineMode(enabled: true)
        library.report(message: "")
        let embedded = InlinePlayer(video: id)
        embedded.progress = { [weak self] playing, time, length in
            self?.library.update(active: playing, elapsed: time, length: length)
        }
        embedded.message = { [weak self] in self?.library.report(message: $0) }
        embedded.finished = { [weak self, weak embedded] in
            DispatchQueue.main.async {
                guard let self, let embedded, self.selectedVideo == id, self.playbackHost.inline === embedded else { return }
                _ = self.library.trackEnded()
            }
        }
        embedded.failed = { [weak self, weak embedded] reason in
            DispatchQueue.main.async {
                guard let self, let embedded, self.playbackHost.inline === embedded else { return }
                self.playbackHost.clear()
                self.library.inlineMode(enabled: false)
                self.library.update(active: false, elapsed: 0, length: 0)
                self.library.report(message: reason + " Nhấn phát để thử lại.")
            }
        }
        playbackHost.show(embedded)
    }

    func stopPlayback() {
        streamJob?.cancel()
        startupDeadline?.cancel()
        observation = nil
        player.pause()
        requestedPlayback = false
        resumeAfterInterruption = false
        player.replaceCurrentItem(with: nil)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        playbackHost.clear()
        library.loading(active: false)
        library.inlineMode(enabled: false)
        alternatives.removeAll()
        retryTrack = nil
        waitingForStream = false
        selectedVideo = nil
        metadata = [:]
        library.update(active: false, elapsed: 0, length: 0)
    }

    func start(id: String, title: String, artist: String) {
        stopPlayback()
        library.report(message: "")
        guard id.hasPrefix("yt:"), MusicCatalog.valid(String(id.dropFirst(3))) else {
            loadTrack(folder.appendingPathComponent(id), title, artist)
            return
        }
        let video = String(id.dropFirst(3))
        selectedVideo = video
        retryTrack = (id, title, artist)
        waitingForStream = true
        library.loading(active: true)
        streamJob = Task { @MainActor in
            let urls = (try? await MusicCatalog.streams(video)) ?? []
            guard !Task.isCancelled, selectedVideo == video else { return }
            waitingForStream = false
            alternatives = Array(urls.prefix(3))
            nextSource(video)
        }
    }

    private func nextSource(_ video: String) {
        guard selectedVideo == video, let track = retryTrack else { return }
        startupDeadline?.cancel()
        observation = nil
        guard !alternatives.isEmpty else { fallback(video); return }
        let source = alternatives.removeFirst()
        library.loading(active: true)
        loadTrack(source, track.1, track.2)
        guard let item = player.currentItem else { return }
        startupDeadline = Task { @MainActor [weak self, weak item] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled, let self, let item, self.player.currentItem === item,
                  self.requestedPlayback, !(self.player.currentTime().seconds > 0.1) else { return }
            self.nextSource(video)
        }
    }

    private func loadTrack(_ url: URL, _ title: String, _ artist: String) {
        let item = AVPlayerItem(url: url)
        metadata = [MPMediaItemPropertyTitle: title, MPMediaItemPropertyArtist: artist]
        if let id = selectedVideo, let art = artworkCache.object(forKey: ("yt:" + id) as NSString),
           let image = UIImage(data: art as Data) {
            metadata[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        observation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self, self.player.currentItem === item else { return }
                if item.status == .failed, let video = self.selectedVideo, self.requestedPlayback { self.nextSource(video); return }
                if item.status == .failed { self.library.report(message: "Không thể phát bài hát.") }
                self.refresh()
            }
        }
        player.replaceCurrentItem(with: item)
        play()
    }

    private func play() {
        do {
            try session.setCategory(.playback)
            try session.setActive(true)
            if let item = player.currentItem, item.duration.isNumeric, item.currentTime() >= item.duration {
                player.seek(to: .zero)
            }
            requestedPlayback = true
            player.play()
        } catch { library.report(message: "Không thể mở phiên âm thanh.") }
        refresh()
    }

    private func pause() {
        if waitingForStream {
            streamJob?.cancel()
            waitingForStream = false
            library.loading(active: false)
        }
        playbackHost.inline?.pause()
        requestedPlayback = false
        player.pause()
        refresh()
    }

    func toggle() {
        if let inline = playbackHost.inline {
            inline.toggle()
        } else if waitingForStream {
            return
        } else if player.currentItem == nil, let track = retryTrack {
            start(id: track.0, title: track.1, artist: track.2)
        } else if player.currentItem != nil {
            player.rate == 0 ? play() : pause()
        }
    }

    func seek(seconds: Double) {
        if let inline = playbackHost.inline { inline.seek(seconds); return }
        guard seconds.isFinite, let total = player.currentItem?.duration.seconds, total.isFinite else { return }
        player.seek(to: CMTime(seconds: min(total, max(0, seconds)), preferredTimescale: 600)) { [weak self] finished in
            if finished { DispatchQueue.main.async { self?.refresh() } }
        }
    }

    private func refresh(publish: Bool = true) {
        guard let item = player.currentItem else { return }
        let time = item.currentTime().seconds
        let duration = item.duration.seconds
        let elapsed = time.isFinite ? time : 0
        let advancing = player.timeControlStatus == .playing && elapsed > 0
        library.loading(active: requestedPlayback && player.timeControlStatus == .waitingToPlayAtSpecifiedRate)
        library.update(active: advancing, elapsed: elapsed, length: duration.isFinite ? duration : 0)
        // Now Playing extrapolates elapsed time from the published rate.
        guard publish else { return }
        metadata[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
        metadata[MPNowPlayingInfoPropertyPlaybackRate] = player.rate
        if duration.isFinite { metadata[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = metadata
    }

    @objc private func failedToEnd(_ note: Notification) {
        guard let item = note.object as? AVPlayerItem else { return }
        DispatchQueue.main.async {
            if self.requestedPlayback, item === self.player.currentItem, let id = self.selectedVideo { self.nextSource(id) }
        }
    }

    @objc private func end(_ note: Notification) {
        guard let item = note.object as? AVPlayerItem, item === player.currentItem else { return }
        startupDeadline?.cancel()
        if !library.trackEnded() { pause(); seek(seconds: 0) }
    }

    @objc private func route(_ note: Notification) {
        if note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
            DispatchQueue.main.async { self.resumeAfterInterruption = false; self.pause() }
        }
    }

    @objc private func interruption(_ note: Notification) {
        if note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue {
            resumeAfterInterruption = requestedPlayback
            pause()
        } else {
            let flags = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            if resumeAfterInterruption && AVAudioSession.InterruptionOptions(rawValue: flags).contains(.shouldResume) { play() }
            resumeAfterInterruption = false
        }
    }

    private func configureControls() {
        let remote = MPRemoteCommandCenter.shared()
        func bind(_ command: MPRemoteCommand, _ action: @escaping (MPRemoteCommandEvent) -> Bool) {
            command.isEnabled = true
            command.addTarget { event in
                let run = { self.player.currentItem != nil && action(event) }
                let ok = Thread.isMainThread ? run() : DispatchQueue.main.sync(execute: run)
                return ok ? .success : .commandFailed
            }
        }
        bind(remote.playCommand) { _ in self.play(); return true }
        bind(remote.pauseCommand) { _ in self.pause(); return true }
        bind(remote.togglePlayPauseCommand) { _ in self.toggle(); return true }
        bind(remote.nextTrackCommand) { _ in self.library.move(delta: 1) }
        bind(remote.previousTrackCommand) { _ in self.library.move(delta: -1) }
        bind(remote.changePlaybackPositionCommand) { event in
            guard let position = event as? MPChangePlaybackPositionCommandEvent else { return false }
            self.seek(seconds: position.positionTime)
            return true
        }
    }
}
