import Darwin
import Foundation

// サイトダウンロード（標準搭載）。
// WebページのHTML本体＋参照されているCSS/JS/画像等を、常に並行取得して
// 専用フォルダーにまとめ、最後に zip にする。
// 名前は「サイト名_Full_save.zip」（例: YouTube_Full_save.zip）。
// サイト名は og:site_name → application-name → <title> の順に取り、
// 取れなければホスト名（例: seasea1010.pages.dev_Full_save.zip）。
// HTMLだけモードは「サイト名_HTML_save.html」の単体ファイルで保存する。
//
// ガード:
// - http/https のみ。localhost・.local・プライベート/ループバック/
//   リンクローカル等のアドレスへ解決されるホストは拒否する
//   （リダイレクト先も毎回検査する）。
// - 保存先は選んだフォルダーの中だけ。ファイル名はサニタイズし、
//   既存のフォルダー/zip/HTMLは上書きせず別名にする。
// - 件数・サイズ上限を設け、取得できなかったリソースと、
//   設定で除外したリソースは理由付きで全部報告する
//   （ログイン必須の401/403も含む）。
// 既知の限界: DNS再解決（リバインディング）の完全な封じ込めは
// URLSession 任せのため、検査と接続の間のすり替えまでは防げない。
// JS実行で後から読み込まれるリソースは対象外（静的HTMLの参照のみ）。

enum WebPageSaveMode: String, CaseIterable, Identifiable {
    case full
    case htmlOnly

    var id: String { rawValue }
    var label: String {
        switch self {
        case .full: return "フル保存（HTML＋リソースをzipに）"
        case .htmlOnly: return "HTMLだけ"
        }
    }
}

/// サイトダウンロードの細かい設定。
struct WebPageSaveOptions {
    var mode: WebPageSaveMode = .full
    var includeImages = true
    var includeCSS = true
    var includeJS = true
    var includeFonts = true
    var includeMedia = true
    var includeOther = true
    /// 外部ドメイン（ページと違うホスト）のリソースを取らない。
    var excludeExternalDomains = false
    /// リソース1件の上限（MB）。0で上限なし（全体上限は別に効く）。
    var maxResourceMB = 50
    /// リソース件数の上限。
    var maxResourceCount = 200
    /// 並行取得数。
    var concurrency = 8
}

struct WebPageSaveProgress: Equatable {
    var phase: String = ""
    var done: Int = 0
    var total: Int = 0
}

struct WebPageSaveFailure: Identifiable, Equatable {
    let id = UUID()
    let url: String
    let reason: String
}

struct WebPageSaveResult {
    /// 保存したフォルダー（HTMLだけの場合は空）。
    let folderPath: String
    /// index.html または HTMLだけ保存のファイル。
    let indexPath: String
    /// まとめた zip（HTMLだけの場合は nil）。
    let zipPath: String?
    let savedCount: Int
    let failures: [WebPageSaveFailure]
    /// 設定で除外したリソース（理由付き）。
    let skipped: [WebPageSaveFailure]
}

enum WebPageSaveError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}

final class WebPageDownloader: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    static let maxHTMLBytes = 20 * 1024 * 1024
    static let maxTotalBytes = 500 * 1024 * 1024

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 120
        config.httpCookieStorage = HTTPCookieStorage.shared
        config.httpShouldSetCookies = true
        config.httpMaximumConnectionsPerHost = 16
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    private var activeTasks: [Int: URLSessionDataTask] = [:]
    private let taskLock = NSLock()

    func cancel() {
        taskLock.lock()
        let tasks = Array(activeTasks.values)
        taskLock.unlock()
        tasks.forEach { $0.cancel() }
    }

    // リダイレクト先もSSRF検査を通す
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard let url = request.url, Self.isAllowed(url) else {
            completionHandler(nil)
            return
        }
        completionHandler(request)
    }

    /// 保存を実行する。progress はメインスレッド以外からも呼ばれる。
    func save(
        pageURL: URL,
        destinationDir: String,
        options: WebPageSaveOptions,
        progress: @escaping (WebPageSaveProgress) -> Void
    ) async throws -> WebPageSaveResult {
        defer { session.invalidateAndCancel() }
        guard Self.isAllowed(pageURL) else {
            throw WebPageSaveError.message(
                "このURLは保存できません（http/https の公開アドレスのみ対応しています）"
            )
        }
        let baseDir = (destinationDir as NSString).expandingTildeInPath
        guard !baseDir.isEmpty else {
            throw WebPageSaveError.message("保存先フォルダーを選んでください")
        }
        try FileManager.default.createDirectory(
            atPath: baseDir, withIntermediateDirectories: true
        )

        progress(WebPageSaveProgress(phase: "ページを取得しています…", done: 0, total: 1))
        let (htmlData, finalURL) = try await fetch(pageURL, maxBytes: Self.maxHTMLBytes)
        let html = String(decoding: htmlData, as: UTF8.self)
        let siteName = Self.siteName(fromHTML: html, url: finalURL)

        if options.mode == .htmlOnly {
            let fileName = Self.uniqueFileName(
                baseDir: baseDir, name: "\(siteName)_HTML_save", extension: "html"
            )
            let path = (baseDir as NSString).appendingPathComponent(fileName)
            guard Self.isInside(path, directory: baseDir) else {
                throw WebPageSaveError.message("保存先の外になるため保存を中止しました")
            }
            try htmlData.write(to: URL(fileURLWithPath: path))
            progress(WebPageSaveProgress(phase: "完了", done: 1, total: 1))
            return WebPageSaveResult(
                folderPath: "", indexPath: path, zipPath: nil,
                savedCount: 0, failures: [], skipped: []
            )
        }

        // フル保存: フォルダーに集めて zip にまとめる
        let folder = try Self.makeUniqueFolder(
            baseDir: baseDir, name: "\(siteName)_Full_save"
        )
        let assetsDir = (folder as NSString).appendingPathComponent("assets")
        try FileManager.default.createDirectory(
            atPath: assetsDir, withIntermediateDirectories: true
        )

        var failures: [WebPageSaveFailure] = []
        var skipped: [WebPageSaveFailure] = []
        var replacements: [(original: String, local: String)] = []
        var cssFiles: [(path: String, text: String, base: URL)] = []
        var totalBytes = htmlData.count
        var savedCount = 0
        var seen = Set<String>()

        // 取得対象を決める（除外設定・件数上限をここで適用）
        func plan(_ urls: [URL]) -> [URL] {
            var planned: [URL] = []
            for url in urls {
                let key = url.absoluteString
                if seen.contains(key) { continue }
                seen.insert(key)
                if let reason = Self.exclusionReason(
                    for: url, pageURL: finalURL, options: options
                ) {
                    skipped.append(WebPageSaveFailure(url: key, reason: reason))
                    continue
                }
                if planned.count + savedCount >= options.maxResourceCount {
                    skipped.append(WebPageSaveFailure(
                        url: key,
                        reason: "リソース数の上限（\(options.maxResourceCount)件）を超えたため取得しませんでした"
                    ))
                    continue
                }
                planned.append(url)
            }
            return planned
        }

        let maxResourceBytes = options.maxResourceMB > 0
            ? options.maxResourceMB * 1024 * 1024
            : Self.maxTotalBytes

        // 1周目: HTMLの参照を並行取得。2周目: CSSの中の url() を並行取得。
        var queue = plan(Self.extractReferences(fromHTML: html, base: finalURL))
        var round = 0
        while !queue.isEmpty, round < 2 {
            round += 1
            let total = queue.count
            progress(WebPageSaveProgress(
                phase: round == 1 ? "リソースを並行取得しています…" : "CSS内のリソースを並行取得しています…",
                done: 0, total: total
            ))
            let fetched = await fetchAll(
                queue, maxBytes: maxResourceBytes,
                concurrency: max(1, options.concurrency)
            ) { done in
                progress(WebPageSaveProgress(
                    phase: "リソースを並行取得しています…", done: done, total: total
                ))
            }
            if Task.isCancelled { throw CancellationError() }

            var nested: [URL] = []
            for item in fetched {
                switch item.result {
                case .success(let data):
                    totalBytes += data.count
                    guard totalBytes <= Self.maxTotalBytes else {
                        failures.append(WebPageSaveFailure(
                            url: item.url.absoluteString,
                            reason: "合計サイズの上限を超えたため保存しませんでした"
                        ))
                        continue
                    }
                    savedCount += 1
                    let fileName = Self.assetFileName(for: item.url, index: savedCount)
                    let path = (assetsDir as NSString).appendingPathComponent(fileName)
                    guard Self.isInside(path, directory: folder) else {
                        failures.append(WebPageSaveFailure(
                            url: item.url.absoluteString,
                            reason: "保存先の外になるため保存しませんでした"
                        ))
                        continue
                    }
                    do {
                        try data.write(to: URL(fileURLWithPath: path))
                    } catch {
                        failures.append(WebPageSaveFailure(
                            url: item.url.absoluteString,
                            reason: "書き込めませんでした: \(error.localizedDescription)"
                        ))
                        continue
                    }
                    replacements.append((item.url.absoluteString, "assets/\(fileName)"))
                    if fileName.lowercased().hasSuffix(".css") {
                        let css = String(decoding: data, as: UTF8.self)
                        cssFiles.append((path: path, text: css, base: item.url))
                        nested += Self.extractReferences(fromCSS: css, base: item.url)
                    }
                case .failure(let error):
                    if error is CancellationError { throw CancellationError() }
                    failures.append(WebPageSaveFailure(
                        url: item.url.absoluteString,
                        reason: Self.failureReason(error)
                    ))
                }
            }
            queue = plan(nested)
        }

        // CSS内の参照を書き換える（assets同士なのでファイル名だけにする）
        for css in cssFiles {
            var text = css.text
            for replacement in replacements {
                let fileName = (replacement.local as NSString).lastPathComponent
                text = text.replacingOccurrences(of: replacement.original, with: fileName)
                if let relative = Self.relativeReference(of: replacement.original, base: css.base),
                   relative.count > 1 {
                    text = text.replacingOccurrences(of: relative, with: fileName)
                }
            }
            try? text.write(toFile: css.path, atomically: true, encoding: .utf8)
        }

        // HTML内の参照を書き換えて保存
        var rewritten = html
        for replacement in replacements.sorted(by: { $0.original.count > $1.original.count }) {
            rewritten = rewritten.replacingOccurrences(
                of: replacement.original, with: replacement.local
            )
            if let relative = Self.relativeReference(of: replacement.original, base: finalURL),
               relative.count > 1 {
                rewritten = rewritten.replacingOccurrences(of: relative, with: replacement.local)
            }
        }
        let indexPath = (folder as NSString).appendingPathComponent("index.html")
        guard Self.isInside(indexPath, directory: folder) else {
            throw WebPageSaveError.message("保存先の外になるため保存を中止しました")
        }
        try rewritten.write(toFile: indexPath, atomically: true, encoding: .utf8)

        // zip にまとめる（サイト名_Full_save.zip）
        progress(WebPageSaveProgress(phase: "zipにまとめています…", done: 1, total: 1))
        let zipName = Self.uniqueFileName(
            baseDir: baseDir, name: "\(siteName)_Full_save", extension: "zip"
        )
        let zipPath = (baseDir as NSString).appendingPathComponent(zipName)
        guard Self.isInside(zipPath, directory: baseDir) else {
            throw WebPageSaveError.message("保存先の外になるため保存を中止しました")
        }
        try ZipWriter.write(folder: folder, to: zipPath)
        progress(WebPageSaveProgress(phase: "完了", done: 1, total: 1))

        return WebPageSaveResult(
            folderPath: folder, indexPath: indexPath, zipPath: zipPath,
            savedCount: savedCount, failures: failures, skipped: skipped
        )
    }

    // MARK: - 並行取得

    private struct Fetched {
        let url: URL
        let result: Result<Data, Error>
    }

    /// 常に並行取得する（直列にしない）。同時実行数だけ絞る。
    private func fetchAll(
        _ urls: [URL],
        maxBytes: Int,
        concurrency: Int,
        onProgress: @escaping (Int) -> Void
    ) async -> [Fetched] {
        await withTaskGroup(of: Fetched.self) { group in
            var results: [Fetched] = []
            var nextIndex = 0
            var done = 0

            func enqueue() {
                guard nextIndex < urls.count else { return }
                let url = urls[nextIndex]
                nextIndex += 1
                group.addTask { [self] in
                    do {
                        let (data, _) = try await fetch(url, maxBytes: maxBytes)
                        return Fetched(url: url, result: .success(data))
                    } catch {
                        return Fetched(url: url, result: .failure(error))
                    }
                }
            }

            for _ in 0..<min(concurrency, urls.count) { enqueue() }
            while let item = await group.next() {
                results.append(item)
                done += 1
                onProgress(done)
                enqueue()
            }
            return results
        }
    }

    private func fetch(_ url: URL, maxBytes: Int) async throws -> (Data, URL) {
        guard Self.isAllowed(url) else {
            throw WebPageSaveError.message("許可されていないアドレスです")
        }
        var request = URLRequest(url: url)
        request.setValue(
            "Mozilla/5.0 (Macintosh; Intel Mac OS X) AppleWebKit/605.1.15 Tidespeed",
            forHTTPHeaderField: "User-Agent"
        )
        let (data, response) = try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<(Data, URLResponse), Error>) in
            var taskID = -1
            let task = session.dataTask(with: request) { [self] data, response, error in
                taskLock.lock()
                activeTasks.removeValue(forKey: taskID)
                taskLock.unlock()
                if let error {
                    if (error as NSError).code == NSURLErrorCancelled {
                        continuation.resume(throwing: CancellationError())
                    } else {
                        continuation.resume(throwing: error)
                    }
                } else if let data, let response {
                    continuation.resume(returning: (data, response))
                } else {
                    continuation.resume(throwing: WebPageSaveError.message("応答がありませんでした"))
                }
            }
            taskID = task.taskIdentifier
            taskLock.lock()
            activeTasks[taskID] = task
            taskLock.unlock()
            task.resume()
        }
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 401 || http.statusCode == 403 {
                throw WebPageSaveError.message(
                    "ログインが必要な可能性があります（HTTP \(http.statusCode)）"
                )
            }
            guard (200..<300).contains(http.statusCode) else {
                throw WebPageSaveError.message("HTTP \(http.statusCode)")
            }
        }
        guard data.count <= maxBytes else {
            throw WebPageSaveError.message("サイズが上限を超えています")
        }
        return (data, response.url ?? url)
    }

    static func failureReason(_ error: Error) -> String {
        if let saveError = error as? WebPageSaveError {
            return saveError.localizedDescription
        }
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case NSURLErrorCancelled: return "中止されました"
            case NSURLErrorTimedOut: return "タイムアウトしました"
            case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
                return "ホストが見つかりませんでした"
            case NSURLErrorNotConnectedToInternet: return "インターネットに接続されていません"
            case NSURLErrorSecureConnectionFailed: return "安全な接続を確立できませんでした"
            default: break
            }
        }
        return error.localizedDescription
    }

    // MARK: - 除外設定

    enum ResourceKind {
        case image, css, js, font, media, other

        var label: String {
            switch self {
            case .image: return "画像"
            case .css: return "CSS"
            case .js: return "JS"
            case .font: return "フォント"
            case .media: return "動画・音声"
            case .other: return "その他"
            }
        }
    }

    static func kind(of url: URL) -> ResourceKind {
        switch url.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "gif", "webp", "svg", "ico", "avif", "bmp":
            return .image
        case "css":
            return .css
        case "js", "mjs":
            return .js
        case "woff", "woff2", "ttf", "otf", "eot":
            return .font
        case "mp4", "webm", "mov", "mp3", "wav", "ogg", "m4a", "m4v":
            return .media
        default:
            return .other
        }
    }

    static func exclusionReason(
        for url: URL, pageURL: URL, options: WebPageSaveOptions
    ) -> String? {
        if options.excludeExternalDomains, url.host != pageURL.host {
            return "外部ドメインのため除外しました（設定）"
        }
        let kind = kind(of: url)
        let included: Bool
        switch kind {
        case .image: included = options.includeImages
        case .css: included = options.includeCSS
        case .js: included = options.includeJS
        case .font: included = options.includeFonts
        case .media: included = options.includeMedia
        case .other: included = options.includeOther
        }
        return included ? nil : "\(kind.label)は取らない設定のため除外しました"
    }

    // MARK: - サイト名

    /// og:site_name → application-name → <title> 先頭 → ホスト名。
    static func siteName(fromHTML html: String, url: URL) -> String {
        let candidates = [
            metaContent(in: html, property: "og:site_name"),
            metaContent(in: html, name: "application-name"),
            titleText(in: html),
        ]
        for candidate in candidates {
            guard let candidate else { continue }
            let cleaned = sanitizeComponent(firstSegment(candidate))
            if !cleaned.isEmpty, cleaned != "webpage" {
                return cleaned
            }
        }
        return sanitizeComponent(url.host ?? "webpage")
    }

    private static func metaContent(in html: String, property: String) -> String? {
        firstCapture(
            in: html,
            pattern: #"<meta[^>]+property\s*=\s*["']"# + property
                + #"["'][^>]+content\s*=\s*["']([^"']+)["']"#
        ) ?? firstCapture(
            in: html,
            pattern: #"<meta[^>]+content\s*=\s*["']([^"']+)["'][^>]+property\s*=\s*["']"#
                + property + #"["']"#
        )
    }

    private static func metaContent(in html: String, name: String) -> String? {
        firstCapture(
            in: html,
            pattern: #"<meta[^>]+name\s*=\s*["']"# + name
                + #"["'][^>]+content\s*=\s*["']([^"']+)["']"#
        )
    }

    private static func titleText(in html: String) -> String? {
        firstCapture(in: html, pattern: #"<title[^>]*>([^<]+)</title>"#)
    }

    /// タイトルの先頭部分だけ取る（例:「YouTube」/「記事名 | サイト名」→「記事名」ではなく
    /// サイト名らしい末尾も候補になるが、og:site_name が無い場合の近似として先頭を使う）。
    private static func firstSegment(_ text: String) -> String {
        let decoded = decodeHTMLEntities(text)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        for separator in [" | ", " - ", " – ", " — ", " :: ", " : "] {
            if let range = decoded.range(of: separator) {
                let head = String(decoded[..<range.lowerBound])
                    .trimmingCharacters(in: .whitespaces)
                if head.count >= 2 { return head }
            }
        }
        return decoded
    }

    private static func decodeHTMLEntities(_ text: String) -> String {
        var result = text
        let entities = [
            "&amp;": "&", "&lt;": "<", "&gt;": ">",
            "&quot;": "\"", "&#39;": "'", "&apos;": "'", "&nbsp;": " ",
        ]
        for (entity, value) in entities {
            result = result.replacingOccurrences(of: entity, with: value)
        }
        return result
    }

    private static func firstCapture(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(
            pattern: pattern, options: [.caseInsensitive]
        ),
        let match = regex.firstMatch(
            in: text, range: NSRange(text.startIndex..., in: text)
        ),
        match.numberOfRanges > 1,
        let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }

    // MARK: - SSRFガード

    static func isAllowed(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host?.lowercased(), !host.isEmpty else {
            return false
        }
        if host == "localhost" || host.hasSuffix(".local") || host.hasSuffix(".internal") {
            return false
        }
        let addresses = resolve(host: host)
        if addresses.isEmpty { return false }
        return addresses.allSatisfy { !isPrivateAddress($0) }
    }

    private static func resolve(host: String) -> [String] {
        var hints = addrinfo()
        hints.ai_socktype = SOCK_STREAM
        var result: UnsafeMutablePointer<addrinfo>?
        let status = getaddrinfo(host, nil, &hints, &result)
        guard status == 0, let first = result else { return [] }
        defer { freeaddrinfo(first) }
        var addresses: [String] = []
        var current: UnsafeMutablePointer<addrinfo>? = first
        while let node = current {
            if let addr = node.pointee.ai_addr {
                var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(
                    addr, node.pointee.ai_addrlen,
                    &buffer, socklen_t(buffer.count), nil, 0, NI_NUMERICHOST
                ) == 0 {
                    addresses.append(String(cString: buffer))
                }
            }
            current = node.pointee.ai_next
        }
        return addresses
    }

    static func isPrivateAddress(_ address: String) -> Bool {
        let lower = address.lowercased()
        if lower.contains(":") {
            if lower == "::1" || lower == "::" { return true }
            if lower.hasPrefix("fe8") || lower.hasPrefix("fe9")
                || lower.hasPrefix("fea") || lower.hasPrefix("feb") { return true }
            if lower.hasPrefix("fc") || lower.hasPrefix("fd") { return true }
            if lower.hasPrefix("::ffff:") {
                return isPrivateAddress(String(lower.dropFirst("::ffff:".count)))
            }
            return false
        }
        let parts = lower.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 4 else { return true }
        let (a, b) = (parts[0], parts[1])
        if a == 0 || a == 10 || a == 127 { return true }
        if a == 172, (16...31).contains(b) { return true }
        if a == 192, b == 168 { return true }
        if a == 169, b == 254 { return true }
        if a == 100, (64...127).contains(b) { return true }
        if a >= 224 { return true }
        return false
    }

    // MARK: - 保存先の安全

    static func isInside(_ path: String, directory: String) -> Bool {
        let standardizedPath = (path as NSString).standardizingPath
        let standardizedDir = (directory as NSString).standardizingPath
        return standardizedPath == standardizedDir
            || standardizedPath.hasPrefix(standardizedDir + "/")
    }

    static func sanitizeComponent(_ name: String) -> String {
        var cleaned = name
        for bad in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|", "\0"] {
            cleaned = cleaned.replacingOccurrences(of: bad, with: "-")
        }
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleaned.hasPrefix(".") { cleaned.removeFirst() }
        while cleaned.hasSuffix(".") { cleaned.removeLast() }
        if cleaned.isEmpty || cleaned == ".." { cleaned = "webpage" }
        if cleaned.count > 80 { cleaned = String(cleaned.prefix(80)) }
        return cleaned
    }

    static func uniqueFileName(baseDir: String, name: String, extension ext: String) -> String {
        let safeName = sanitizeComponent(name)
        var candidate = "\(safeName).\(ext)"
        var suffix = 2
        while FileManager.default.fileExists(
            atPath: (baseDir as NSString).appendingPathComponent(candidate)
        ) {
            candidate = "\(safeName)-\(suffix).\(ext)"
            suffix += 1
        }
        return candidate
    }

    static func makeUniqueFolder(baseDir: String, name: String) throws -> String {
        let safeName = sanitizeComponent(name)
        var candidate = (baseDir as NSString).appendingPathComponent(safeName)
        var suffix = 2
        while FileManager.default.fileExists(atPath: candidate) {
            candidate = (baseDir as NSString)
                .appendingPathComponent("\(safeName)-\(suffix)")
            suffix += 1
        }
        guard isInside(candidate, directory: baseDir) else {
            throw WebPageSaveError.message("保存先の外になるため保存を中止しました")
        }
        try FileManager.default.createDirectory(
            atPath: candidate, withIntermediateDirectories: true
        )
        return candidate
    }

    static func assetFileName(for url: URL, index: Int) -> String {
        var name = url.lastPathComponent
        if name.isEmpty || !name.contains(".") {
            name = "resource-\(index)"
        }
        return String(format: "%03d-%@", index, sanitizeComponent(name))
    }

    static func relativeReference(of absolute: String, base: URL) -> String? {
        guard let url = URL(string: absolute),
              url.host == base.host else { return nil }
        var relative = url.path
        if let query = url.query, !query.isEmpty {
            relative += "?" + query
        }
        return relative.isEmpty ? nil : relative
    }

    // MARK: - 参照の抽出

    static func extractReferences(fromHTML html: String, base: URL) -> [URL] {
        var found: [URL] = []
        // リソース参照だけを取る（<a href> のページリンクは辿らない）
        let patterns = [
            #"<link[^>]+href\s*=\s*["']([^"']+)["']"#,
            #"<(?:script|img|source|video|audio|iframe|embed|track|input)[^>]+src\s*=\s*["']([^"']+)["']"#,
            #"<video[^>]+poster\s*=\s*["']([^"']+)["']"#,
        ]
        for pattern in patterns {
            found += matches(in: html, pattern: pattern)
                .compactMap { resolveReference($0, base: base) }
        }
        for srcset in matches(in: html, pattern: #"srcset\s*=\s*["']([^"']+)["']"#) {
            for candidate in srcset.split(separator: ",") {
                let urlPart = candidate.trimmingCharacters(in: .whitespaces)
                    .split(separator: " ").first.map(String.init) ?? ""
                if let url = resolveReference(urlPart, base: base) {
                    found.append(url)
                }
            }
        }
        found += extractReferences(fromCSS: html, base: base)
        return dedupe(found)
    }

    static func extractReferences(fromCSS css: String, base: URL) -> [URL] {
        matches(in: css, pattern: #"url\(\s*['"]?([^'")]+)['"]?\s*\)"#)
            .compactMap { resolveReference($0, base: base) }
    }

    private static func resolveReference(_ reference: String, base: URL) -> URL? {
        let trimmed = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.hasPrefix("#"),
              !trimmed.lowercased().hasPrefix("data:"),
              !trimmed.lowercased().hasPrefix("javascript:"),
              !trimmed.lowercased().hasPrefix("mailto:"),
              !trimmed.lowercased().hasPrefix("tel:"),
              let url = URL(string: trimmed, relativeTo: base)?.absoluteURL,
              url.scheme == "http" || url.scheme == "https" else {
            return nil
        }
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.fragment = nil
        return components?.url ?? url
    }

    private static func matches(in text: String, pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(
            pattern: pattern, options: [.caseInsensitive]
        ) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard match.numberOfRanges > 1,
                  let groupRange = Range(match.range(at: 1), in: text) else {
                return nil
            }
            return String(text[groupRange])
        }
    }

    private static func dedupe(_ urls: [URL]) -> [URL] {
        var seen = Set<String>()
        return urls.filter { seen.insert($0.absoluteString).inserted }
    }
}

// MARK: - zip書き出し（無圧縮store形式）

/// フォルダーの中身を zip にまとめる。外部コマンドに頼らない自前実装。
/// 画像・動画等は元々圧縮済みが多いため無圧縮で十分で、確実に開ける。
enum ZipWriter {
    static func write(folder: String, to zipPath: String) throws {
        let fileManager = FileManager.default
        guard let enumerator = fileManager.enumerator(atPath: folder) else {
            throw WebPageSaveError.message("zipにまとめるファイルが見つかりませんでした")
        }
        var entries: [(name: String, data: Data)] = []
        for case let relative as String in enumerator {
            let fullPath = (folder as NSString).appendingPathComponent(relative)
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: fullPath, isDirectory: &isDirectory),
                  !isDirectory.boolValue else { continue }
            let data = try Data(contentsOf: URL(fileURLWithPath: fullPath))
            entries.append((name: relative, data: data))
        }
        entries.sort { $0.name < $1.name }

        var zip = Data()
        var central = Data()
        for entry in entries {
            let nameData = Data(entry.name.utf8)
            let crc = crc32(entry.data)
            let offset = UInt32(zip.count)
            let size = UInt32(entry.data.count)

            // ローカルファイルヘッダー
            zip.appendLE(UInt32(0x0403_4B50))
            zip.appendLE(UInt16(20))          // 必要バージョン
            zip.appendLE(UInt16(0x0800))      // UTF-8ファイル名フラグ
            zip.appendLE(UInt16(0))           // 無圧縮
            zip.appendLE(UInt16(0))           // 時刻
            zip.appendLE(UInt16(0x21))        // 日付 1980-01-01
            zip.appendLE(crc)
            zip.appendLE(size)
            zip.appendLE(size)
            zip.appendLE(UInt16(nameData.count))
            zip.appendLE(UInt16(0))           // 拡張フィールド長
            zip.append(nameData)
            zip.append(entry.data)

            // セントラルディレクトリ
            central.appendLE(UInt32(0x0201_4B50))
            central.appendLE(UInt16(20))      // 作成バージョン
            central.appendLE(UInt16(20))
            central.appendLE(UInt16(0x0800))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0x21))
            central.appendLE(crc)
            central.appendLE(size)
            central.appendLE(size)
            central.appendLE(UInt16(nameData.count))
            central.appendLE(UInt16(0))       // 拡張
            central.appendLE(UInt16(0))       // コメント
            central.appendLE(UInt16(0))       // ディスク番号
            central.appendLE(UInt16(0))       // 内部属性
            central.appendLE(UInt32(0))       // 外部属性
            central.appendLE(offset)
            central.append(nameData)
        }
        let centralOffset = UInt32(zip.count)
        zip.append(central)
        // 終端レコード
        zip.appendLE(UInt32(0x0605_4B50))
        zip.appendLE(UInt16(0))
        zip.appendLE(UInt16(0))
        zip.appendLE(UInt16(entries.count))
        zip.appendLE(UInt16(entries.count))
        zip.appendLE(UInt32(central.count))
        zip.appendLE(centralOffset)
        zip.appendLE(UInt16(0))

        try zip.write(to: URL(fileURLWithPath: zipPath))
    }

    private static let crcTable: [UInt32] = (0..<256).map { value in
        var crc = UInt32(value)
        for _ in 0..<8 {
            crc = (crc & 1) != 0 ? (0xEDB8_8320 ^ (crc >> 1)) : (crc >> 1)
        }
        return crc
    }

    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc = crcTable[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFF_FFFF
    }
}

extension Data {
    mutating func appendLE(_ value: UInt16) {
        var little = value.littleEndian
        Swift.withUnsafeBytes(of: &little) { append(contentsOf: $0) }
    }

    mutating func appendLE(_ value: UInt32) {
        var little = value.littleEndian
        Swift.withUnsafeBytes(of: &little) { append(contentsOf: $0) }
    }
}
