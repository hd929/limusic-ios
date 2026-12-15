import UIKit
import ImageIO
import UniformTypeIdentifiers
import AVFoundation
import MediaPlayer
import LiMusicKit

@main
final class App: UIResponder, UIApplicationDelegate, AudioHost, UIDocumentPickerDelegate {
    var window: UIWindow?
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
        window.rootViewController = library.screen()
        window.makeKeyAndVisible()
        configureControls()
        clock = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 2),
                                               queue: .main) { [weak self] _ in self?.refresh(publish: false) }
        let center = NotificationCenter.default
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

    func start(id: String, title: String, artist: String) {
        let item = AVPlayerItem(url: folder.appendingPathComponent(id))
        metadata = [MPMediaItemPropertyTitle: title, MPMediaItemPropertyArtist: artist]
        observation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self, self.player.currentItem === item else { return }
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
        requestedPlayback = false
        player.pause()
        refresh()
    }

    func toggle() { player.rate == 0 ? play() : pause() }

    func seek(seconds: Double) {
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
        library.update(active: player.rate != 0, elapsed: elapsed, length: duration.isFinite ? duration : 0)
        // Now Playing extrapolates elapsed time from the published rate.
        guard publish else { return }
        metadata[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
        metadata[MPNowPlayingInfoPropertyPlaybackRate] = player.rate
        if duration.isFinite { metadata[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = metadata
    }

    @objc private func end(_ note: Notification) {
        guard let item = note.object as? AVPlayerItem, item === player.currentItem else { return }
        if !library.move(delta: 1) { pause(); seek(seconds: 0) }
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
