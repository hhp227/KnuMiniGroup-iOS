//
//  YouTubePlayerView.swift
//  knu_minigroup
//
//  게시글에 첨부된 유튜브 영상을 재생하는 뷰 — Android ui.YouTubeWebView 대응
//

import UIKit
import WebKit

class YouTubePlayerView: UIView {
    private let webView: WKWebView

    private var videoId: String?

    override init(frame: CGRect) {
        let configuration = WKWebViewConfiguration()

        configuration.allowsInlineMediaPlayback = true
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init(frame: frame)
        backgroundColor = .black
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(webView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // 댓글이 갱신될 때마다 다시 불리므로, 같은 영상이면 재생 중인 상태를 그대로 둔다
    func load(videoId: String) {
        if self.videoId != videoId {
            let id = videoId.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_"))) ?? ""
            let html = """
            <!DOCTYPE html><html><head><meta name="viewport" content="width=device-width, initial-scale=1">
            <style>body{margin:0;background:#000}iframe{position:absolute;width:100%;height:100%;border:0}</style></head>
            <body><iframe src="https://www.youtube.com/embed/\(id)?playsinline=1" referrerpolicy="strict-origin-when-cross-origin"
            allow="autoplay; encrypted-media; fullscreen; picture-in-picture" allowfullscreen></iframe></body></html>
            """

            self.videoId = videoId
            // YouTube는 어느 앱에서 재생하는지 알 수 없으면 오류 153으로 막는다. 번들 ID로 만든 주소를 baseURL로 주면 Referer로 전달된다
            webView.loadHTMLString(html, baseURL: URL(string: "https://\(Bundle.main.bundleIdentifier ?? "")"))
        }
    }

    private func openExternal(_ url: URL?) {
        if let url = url, url.scheme == "https" || url.scheme == "http" {
            UIApplication.shared.open(url)
        }
    }
}

// 영상 제목이나 YouTube 로고를 누르면 이 뷰 안에서 이동하지 않고 YouTube 앱이나 브라우저로 연다
extension YouTubePlayerView: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.navigationType == .linkActivated {
            openExternal(navigationAction.request.url)
            decisionHandler(.cancel)
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        openExternal(navigationAction.request.url)
        return nil
    }
}
