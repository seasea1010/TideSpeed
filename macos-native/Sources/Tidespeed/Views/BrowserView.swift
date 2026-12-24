import AppKit
import SwiftUI
import WebKit

// 内蔵ブラウザ画面。本家レールの「ブラウザ」から開く。
// WKWebView でページを表示し、ダウンロードになる遷移は
// Cookie / Referer / User-Agent を引き継いでタスク化する。
// ログイン状態は WKWebView の既定データストアに保持される。

struct BrowserPageView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    @State private var addressText = "https://github.com/seasea1010/TideSpeed/actions"
    @State private var canGoBack = false
    @State private var canGoForward = false
    @State private var isLoading = false
    @State private var notice: String?
    @FocusState private var addressFocused: Bool
    @State private var pendingDownloadURL: String?

    // View の再生成で WebView が作り直されないよう StateObject で保持する
    @StateObject private var model = BrowserModel()
    private var webView: WKWebView { model.webView }

    private var palette: TPalette {
        TPalette(dark: colorScheme == .dark, themeColorKey: state.themeColorKey)
    }

    @ViewBuilder
    var body: some View {
        if #available(macOS 26.0, *) {
            browserContent
                .safeAreaBar(edge: .top, spacing: 0) { toolbar }
        } else {
            VStack(spacing: 0) {
                toolbar
                browserContent
            }
        }
    }

    private var toolbar: some View {
            HStack(spacing: 8) {
                iconButton(systemImage: "chevron.left", help: "戻る", disabled: !canGoBack) {
                    webView.goBack()
                }
                iconButton(systemImage: "chevron.right", help: "進む", disabled: !canGoForward) {
                    webView.goForward()
                }
                iconButton(systemImage: isLoading ? "xmark" : "arrow.clockwise",
                           help: isLoading ? "中止" : "再読み込み", disabled: false) {
                    if isLoading {
                        webView.stopLoading()
                    } else {
                        webView.reload()
                    }
                }
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.searchHint)
                    TextField("URLを入力", text: $addressText)
                        .accessibilityLabel("アドレス")
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .foregroundStyle(palette.textPrimary)
                        .focused($addressFocused)
                        .onSubmit { loadAddress() }
                }
                .padding(.horizontal, 12)
                .frame(height: 36)
                .glassPill(interactive: true)

                Button("このページをダウンロード") {
                    if let url = webView.url?.absoluteString {
                        createTask(url: url)
                    }
                }
                .glassButton()
            }
            .padding(.horizontal, 24)
            .frame(height: TLayout.contentHeaderHeight)
            .padding(.top, TLayout.glassFloatingInset)
    }

    private var browserContent: some View {
        VStack(spacing: 0) {
            if let notice {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundStyle(palette.brand)
                    Text(notice)
                        .font(.callout)
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    Button {
                        self.notice = nil
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .glassCard(cornerRadius: 12)
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
            }

            WebViewRepresentable(
                webView: webView,
                onStateChange: { back, forward, loading, url in
                    canGoBack = back
                    canGoForward = forward
                    isLoading = loading
                    // 入力中はアドレス欄を上書きしない
                    if let url, !url.isEmpty, !addressFocused {
                        addressText = url
                    }
                },
                onDownload: { url in
                    pendingDownloadURL = url
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            if webView.url == nil {
                loadAddress()
            }
        }
        .onChange(of: pendingDownloadURL) { url in
            guard let url else { return }
            pendingDownloadURL = nil
            createTask(url: url)
        }
    }

    private func iconButton(systemImage: String, help: String, disabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14))
                .foregroundStyle(disabled ? palette.textMuted.opacity(0.5) : palette.textSecondary)
                .frame(width: 38, height: 38)
                .glassDisc(interactive: true)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .help(help)
.accessibilityLabel(help)
    }

    private func loadAddress() {
        var text = addressText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if !text.contains("://") {
            text = "https://" + text
        }
        guard let url = URL(string: text) else {
            notice = "URLの形式が正しくありません"
            return
        }
        webView.load(URLRequest(url: url))
    }

    /// Cookie / Referer / UA を引き継いでタスクを作る（本家のブラウザ捕捉と同じ）。
    private func createTask(url: String) {
        let referer = webView.url?.absoluteString ?? ""
        let userAgent = webView.customUserAgent ?? ""
        webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
            let cookieHeader = cookies
                .filter { cookie in
                    guard let host = URL(string: url)?.host else { return false }
                    return host == cookie.domain || host.hasSuffix(cookie.domain)
                }
                .map { "\($0.name)=\($0.value)" }
                .joined(separator: "; ")
            Task { @MainActor in
                do {
                    var header: [String: String] = [:]
                    if !cookieHeader.isEmpty { header["Cookie"] = cookieHeader }
                    if !referer.isEmpty { header["Referer"] = referer }
                    if !userAgent.isEmpty { header["User-Agent"] = userAgent }
                    let body: [String: Any] = [
                        "req": [
                            "url": url,
                            "extra": ["method": "GET", "header": header],
                            "labels": ["tidespeed.browserCapture": "1"],
                        ],
                        "opts": ["path": state.configString(["downloadDir"])],
                    ]
                    _ = try await state.invokeJSON(method: "POST", path: "api/v1/tasks", body: body)
                    await state.refresh()
                    notice = "ダウンロードを開始しました: \(url)"
                } catch {
                    notice = "タスクを作成できませんでした: \(error.localizedDescription)"
                }
            }
        }
    }
}

final class BrowserModel: ObservableObject {
    let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
}

struct WebViewRepresentable: NSViewRepresentable {
    let webView: WKWebView
    let onStateChange: (Bool, Bool, Bool, String?) -> Void
    let onDownload: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onStateChange: onStateChange, onDownload: onDownload)
    }

    func makeNSView(context: Context) -> WKWebView {
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        context.coordinator.onStateChange = onStateChange
        context.coordinator.onDownload = onDownload
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var onStateChange: (Bool, Bool, Bool, String?) -> Void
        var onDownload: (String) -> Void

        init(onStateChange: @escaping (Bool, Bool, Bool, String?) -> Void,
             onDownload: @escaping (String) -> Void) {
            self.onStateChange = onStateChange
            self.onDownload = onDownload
        }

        private func report(_ webView: WKWebView) {
            onStateChange(webView.canGoBack, webView.canGoForward,
                          webView.isLoading, webView.url?.absoluteString)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            report(webView)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            report(webView)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            report(webView)
        }

        /// ダウンロードになるレスポンスはタスク化して遷移を止める。
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
        ) {
            let response = navigationResponse.response
            let disposition = (response as? HTTPURLResponse)?
                .value(forHTTPHeaderField: "Content-Disposition") ?? ""
            let mime = response.mimeType ?? ""
            let isAttachment = disposition.lowercased().contains("attachment")
            let isDownloadable = !navigationResponse.canShowMIMEType
                || mime == "application/octet-stream"
                || mime == "application/zip"
            if isAttachment || isDownloadable, let url = response.url?.absoluteString {
                decisionHandler(.cancel)
                onDownload(url)
                return
            }
            decisionHandler(.allow)
        }
    }
}
