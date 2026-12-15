import UIKit
import WebKit

// Keep the provider's player and controls visible for tracks without an AVPlayer URL.
final class MusicBrowser: UIViewController {
    private let page: URL
    private let external: URL
    private let web: WKWebView

    init(query: String, video: String? = nil) {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        web = WKWebView(frame: .zero, configuration: config)
        if let id = video, MusicCatalog.valid(id) {
            page = URL(string: "https://www.youtube.com/embed/\(id)?playsinline=1&autoplay=1")!
            external = URL(string: "https://music.youtube.com/watch?v=\(id)")!
        } else {
            var url = URLComponents(string: "https://music.youtube.com/search")!
            url.queryItems = [URLQueryItem(name: "q", value: query)]
            page = url.url!
            external = url.url!
        }
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = page == external ? "YouTube Music" : nil
        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(closePage))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Mở ngoài", style: .plain, target: self, action: #selector(openOutside))
        if page != external {
            let button = UIButton(type: .system)
            button.setTitle("YouTube Music ↗", for: .normal)
            button.addTarget(self, action: #selector(openMusic), for: .touchUpInside)
            navigationItem.titleView = button
        }
        view.backgroundColor = .black
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: guide.topAnchor),
            web.bottomAnchor.constraint(equalTo: guide.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: guide.trailingAnchor)
        ])
        var request = URLRequest(url: page)
        if let bundle = Bundle.main.bundleIdentifier {
            request.setValue("https://\(bundle.lowercased())/", forHTTPHeaderField: "Referer")
        }
        web.load(request)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if navigationController?.presentingViewController == nil { web.pauseAllMediaPlayback(completionHandler: nil) }
    }

    @objc private func openMusic() {
        web.load(URLRequest(url: external))
    }

    @objc private func closePage() {
        web.pauseAllMediaPlayback(completionHandler: nil)
        dismiss(animated: true)
    }

    @objc private func openOutside() {
        closePage()
        UIApplication.shared.open(external)
    }
}