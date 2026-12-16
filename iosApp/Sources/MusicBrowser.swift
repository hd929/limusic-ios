import UIKit
import WebKit

/// A stable sibling of the Compose controller. Changing tab or opening Now Playing
/// never detaches a playing iframe, and the provider controls remain visible.
final class PlaybackHost: UIViewController {
    private let stack = UIStackView()
    private var sizing: NSLayoutConstraint?
    private(set) var inline: InlinePlayer?

    func mount(_ child: UIViewController) {
        view.backgroundColor = .black
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor)
        ])
        addChild(child)
        stack.addArrangedSubview(child.view)
        child.didMove(toParent: self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        resizePlayer()
    }

    private func resizePlayer() {
        guard let inline else { return }
        let landscape = view.bounds.width > view.bounds.height
        let axis: NSLayoutConstraint.Axis = landscape ? .horizontal : .vertical
        guard sizing == nil || stack.axis != axis else { return }
        sizing?.isActive = false
        stack.axis = axis
        sizing = landscape ? inline.view.widthAnchor.constraint(equalTo: stack.widthAnchor, multiplier: 0.46)
                           : inline.view.heightAnchor.constraint(equalToConstant: 206)
        sizing?.isActive = true
    }

    func show(_ player: InlinePlayer) {
        clear()
        inline = player
        stack.insertArrangedSubview(player.view, at: 0)
        resizePlayer()
        view.layoutIfNeeded()
        player.load()
    }

    func clear() {
        sizing?.isActive = false
        sizing = nil
        inline?.stop()
        inline?.view.removeFromSuperview()
        inline = nil
        stack.axis = .vertical
    }
}

@MainActor
final class InlinePlayer: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    let view: WKWebView
    private let video: String
    private var deadline: Task<Void, Never>?
    private var active = true
    private var ended = false
    var progress: ((Bool, Double, Double) -> Void)?
    var message: ((String) -> Void)?
    var finished: (() -> Void)?
    var failed: ((String) -> Void)?

    init(video: String) {
        self.video = video
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        view = WKWebView(frame: .zero, configuration: config)
        super.init()
        view.scrollView.isScrollEnabled = false
        view.isOpaque = false
        view.backgroundColor = .black
        view.navigationDelegate = self
        view.configuration.userContentController.add(self, name: "music")
    }

    func load() {
        guard MusicCatalog.valid(video), let bundle = Bundle.main.bundleIdentifier,
              let origin = URL(string: "https://\(bundle.lowercased())/") else { failed?("Không thể tải trình phát."); return }
        view.loadHTMLString(PlayerDocument.html(video), baseURL: origin)
        deadline = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            guard !Task.isCancelled else { return }
            self?.failed?("Không thể tải trình phát.")
        }
    }

    func stop() {
        active = false
        deadline?.cancel()
        view.configuration.userContentController.removeScriptMessageHandler(forName: "music")
        view.pauseAllMediaPlayback(completionHandler: nil)
        view.stopLoading()
    }

    func toggle() { view.evaluateJavaScript("window.toggleTrack()") }
    func pause() { view.evaluateJavaScript("window.track?.pauseVideo()") }
    func seek(_ seconds: Double) {
        guard seconds.isFinite else { return }
        view.evaluateJavaScript("window.track?.seekTo(\(max(0, seconds)), true)")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if active { failed?("Không thể tải trình phát.") }
    }

    func userContentController(_ controller: WKUserContentController, didReceive event: WKScriptMessage) {
        guard active, event.frameInfo.isMainFrame, let data = event.body as? [String: Any],
              let kind = data["kind"] as? String else { return }
        switch kind {
        case "error":
            deadline?.cancel()
            switch data["code"] as? Int ?? 0 {
            case 101, 150: failed?("Chủ sở hữu không cho phép phát bài này trong ứng dụng.")
            case 100: failed?("Bài hát đã bị gỡ hoặc đặt ở chế độ riêng tư.")
            case 153: failed?("YouTube không xác nhận được ứng dụng.")
            case -1: failed?("Kết nối quá chậm hoặc luồng nhạc bị gián đoạn.")
            default: failed?("YouTube không phát được bài này.")
            }
        case "blocked": deadline?.cancel(); message?("Chạm nút phát trong khung nhạc để bắt đầu.")
        case "state":
            guard let state = data["state"] as? Int,
                  let time = data["time"] as? Double, let duration = data["duration"] as? Double,
                  time.isFinite, duration.isFinite else { return }
            if state == 1 || state == 2 { deadline?.cancel() }
            if state == 1 { ended = false; message?("") }
            progress?(state == 1 && time > 0, max(0, time), max(0, duration))
            if state == 0 && !ended { ended = true; finished?() }
        default: break
        }
    }
}
