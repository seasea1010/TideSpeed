import Foundation
import SwiftUI

// 接続テスト画面。サイドバー（レール）の「接続テスト」から開く。
// 計測は Fast.com（Netflix Open Connect）。方式は自作拡張
// fast-speedtest-extension-based の実装に合わせる:
//   - 既知トークンで api.fast.com からサーバー一覧を1リクエスト取得
//     （ダメなら fast.com 本体の JS から現在のトークンを取り直す）
//   - 宛先は https の *.nflxvideo.net だけを受け付ける
//   - Ping は HEAD、ダウンロード／アップロードは range/0-26214400
//     （25 MiB）を4並列。エラー応答の分は数えない
// 計測中・結果・エラー・再計測の状態を全部画面に出し、
// 失敗を静かに握りつぶさない。

struct SpeedTestPageView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var model = SpeedTestModel()

    private var palette: TPalette {
        TPalette(dark: colorScheme == .dark, themeColorKey: state.themeColorKey)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("接続テスト")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                    Text("Fast.com（Netflix）で Ping・ダウンロード・アップロード速度を計測します。計測には数百MBの通信を使うことがあります。")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                mainCard
                resultCards

                if let error = model.errorMessage {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(palette.error)
                        Text(error)
                            .font(.callout)
                            .foregroundStyle(palette.textPrimary)
                            .textSelection(.enabled)
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(cornerRadius: 14, tint: palette.error.opacity(0.25))
                }

                if !model.serverLabel.isEmpty {
                    Text("サーバー: \(model.serverLabel)")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textMuted)
                }
            }
            .padding(32)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { model.prefetch() }
        .onDisappear { model.cancelForDisappear() }
    }

    private var mainCard: some View {
        VStack(spacing: 14) {
            Text(model.phaseLabel)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.textSecondary)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(model.headlineValue)
                    .font(.system(size: 56, weight: .bold).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
                    .contentTransition(.numericText())
                Text(model.headlineUnit)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
            }

            if model.isRunning {
                ProgressView(value: model.progressFraction)
                    .progressViewStyle(.linear)
                    .tint(palette.brand)
                    .frame(maxWidth: 420)
            }

            HStack(spacing: 10) {
                if model.isRunning {
                    Button("中止") { model.cancel() }
                        .glassButton()
                } else {
                    Button {
                        model.start()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "gauge.with.dots.needle.67percent")
                            Text(model.hasResult ? "再計測" : "計測開始")
                        }
                        .frame(minWidth: 120)
                    }
                    .buttonStyle(PrimaryActionButtonStyle(palette: palette))
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: TLayout.glassRadius)
        .animation(.easeInOut(duration: 0.25), value: model.headlineValue)
    }

    private var resultCards: some View {
        HStack(spacing: 12) {
            resultCard(title: "Ping", systemImage: "waveform.path.ecg",
                       value: model.pingMs.map { String(format: "%.0f", $0) } ?? "—",
                       unit: "ms",
                       active: model.phase == .pinging)
            resultCard(title: "ダウンロード", systemImage: "arrow.down",
                       value: model.downloadMbps.map { Self.formatMbps($0) } ?? "—",
                       unit: "Mbps",
                       active: model.phase == .downloading)
            resultCard(title: "アップロード", systemImage: "arrow.up",
                       value: model.uploadMbps.map { Self.formatMbps($0) } ?? "—",
                       unit: "Mbps",
                       active: model.phase == .uploading)
        }
    }

    private func resultCard(title: String, systemImage: String, value: String,
                            unit: String, active: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(active ? palette.brand : palette.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 26, weight: .bold).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
                Text(unit)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
            }
            if active {
                ProgressView().controlSize(.small)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 14, tint: active ? palette.brand.opacity(0.18) : nil)
    }

    static func formatMbps(_ value: Double) -> String {
        if value >= 100 { return String(format: "%.0f", value) }
        if value >= 10 { return String(format: "%.1f", value) }
        return String(format: "%.2f", value)
    }
}

// MARK: - 計測モデル

@MainActor
final class SpeedTestModel: ObservableObject {
    enum Phase: Equatable {
        case idle, discovering, pinging, downloading, uploading, done, failed
    }

    @Published var phase: Phase = .idle
    @Published var pingMs: Double?
    @Published var downloadMbps: Double?
    @Published var uploadMbps: Double?
    @Published var liveMbps: Double = 0
    @Published var progressFraction: Double = 0
    @Published var serverLabel = ""
    @Published var errorMessage: String?

    private var targets: [FastTarget] = []
    private var runTask: Task<Void, Never>?
    private var prefetchTask: Task<Void, Never>?
    /// 計測世代。古い計測・先読みの完了が新しい状態を上書きしないための印。
    private var generation = 0
    /// 実行中の転送フェーズのエンジン（中止で確実に止めるため保持）。
    private var activeEngine: FastTransferEngine?

    var isRunning: Bool {
        phase == .discovering || phase == .pinging
            || phase == .downloading || phase == .uploading
    }

    var hasResult: Bool { phase == .done || phase == .failed }

    var phaseLabel: String {
        switch phase {
        case .idle: return "計測開始を押してください"
        case .discovering: return "Fast.com のサーバーを探しています…"
        case .pinging: return "Ping を計測中…"
        case .downloading: return "ダウンロード速度を計測中…"
        case .uploading: return "アップロード速度を計測中…"
        case .done: return "計測完了"
        case .failed: return "計測に失敗しました"
        }
    }

    var headlineValue: String {
        switch phase {
        case .downloading, .uploading:
            return SpeedTestPageView.formatMbps(liveMbps)
        case .pinging:
            return pingMs.map { String(format: "%.0f", $0) } ?? "…"
        case .done:
            return downloadMbps.map { SpeedTestPageView.formatMbps($0) } ?? "—"
        default:
            return downloadMbps.map { SpeedTestPageView.formatMbps($0) } ?? "—"
        }
    }

    var headlineUnit: String {
        phase == .pinging ? "ms" : "Mbps"
    }

    /// 画面を開いた時点でサーバーだけ先に取っておく（開始の反応を速くする）。
    func prefetch() {
        guard targets.isEmpty, !isRunning, prefetchTask == nil else { return }
        let gen = generation
        prefetchTask = Task { [weak self] in
            defer { self?.prefetchTask = nil }
            do {
                let found = try await FastCom.discoverTargets()
                guard let self, self.generation == gen, !self.isRunning else { return }
                self.targets = found
                self.serverLabel = found.first?.label ?? ""
            } catch {
                guard let self, self.generation == gen, !self.isRunning,
                      !(error is CancellationError) else { return }
                // 開始時に再試行するので、ここでは理由だけ小さく出す
                self.errorMessage = "サーバー取得に失敗しました（計測開始で再試行します）: \(error.localizedDescription)"
            }
        }
    }

    func start() {
        guard !isRunning else { return }
        generation += 1
        let gen = generation
        prefetchTask?.cancel()
        prefetchTask = nil
        errorMessage = nil
        pingMs = nil
        downloadMbps = nil
        uploadMbps = nil
        liveMbps = 0
        progressFraction = 0
        phase = .discovering
        runTask = Task { [weak self] in await self?.run(generation: gen) }
    }

    /// 中止ボタン専用。内部の打ち切り（期限・失敗）ではここを通らないので、
    /// 「計測を中止しました」は本当に中止した時だけ出る。
    func cancel() {
        guard isRunning else { return }
        generation += 1
        runTask?.cancel()
        runTask = nil
        activeEngine?.close()
        activeEngine = nil
        phase = .idle
        liveMbps = 0
        progressFraction = 0
        errorMessage = "計測を中止しました"
    }

    /// 画面を離れたら計測も止める（裏で通信し続けない）。表示は変えない。
    func cancelForDisappear() {
        prefetchTask?.cancel()
        prefetchTask = nil
        guard isRunning else { return }
        generation += 1
        runTask?.cancel()
        runTask = nil
        activeEngine?.close()
        activeEngine = nil
        phase = .idle
        liveMbps = 0
        progressFraction = 0
    }

    private func run(generation gen: Int) async {
        do {
            if targets.isEmpty {
                phase = .discovering
                let found = try await FastCom.discoverTargets()
                guard gen == generation else { return }
                targets = found
                serverLabel = found.first?.label ?? ""
            }
            guard let first = targets.first else {
                throw FastComError.message("Fast.com のサーバーが見つかりませんでした")
            }

            phase = .pinging
            progressFraction = 0.05
            let ping = try await FastCom.measurePing(target: first)
            guard gen == generation else { return }
            pingMs = ping

            phase = .downloading
            let download = try await measureTransfer(upload: false, generation: gen)
            guard gen == generation else { return }
            downloadMbps = download

            phase = .uploading
            let upload = try await measureTransfer(upload: true, generation: gen)
            guard gen == generation else { return }
            uploadMbps = upload

            phase = .done
            progressFraction = 1
            liveMbps = 0
        } catch is CancellationError {
            // cancel() / cancelForDisappear() 側で状態を戻してある。
            // 世代が同じままのキャンセルは想定外なので、止まったままに
            // せず理由を出して失敗にする。
            guard gen == generation else { return }
            phase = .failed
            liveMbps = 0
            progressFraction = 0
            errorMessage = "計測が途中で打ち切られました。再計測してください"
        } catch {
            guard gen == generation else { return }
            phase = .failed
            liveMbps = 0
            progressFraction = 0
            // サーバー一覧が古くなっている可能性があるので次回取り直す
            targets = []
            errorMessage = "計測できませんでした: \(error.localizedDescription)"
        }
    }

    /// 本家（Flutter版）と同じく8秒流し、立ち上がり1.5秒を除いて平均を出す。
    /// どの経路でも必ず終わるよう、期限・停滞・全ワーカー失敗の
    /// 3つの打ち切りを持ち、ワーカー待ちにも上限を付ける。
    private func measureTransfer(upload: Bool, generation gen: Int) async throws -> Double {
        let duration: TimeInterval = 8
        let warmup: TimeInterval = 1.5
        let counter = ByteCounter()
        let state = TransferState()
        // フェーズごとに新しいエンジン。期限後に新規リクエストが
        // 始まって待ちが伸びる競合を、close() で入口ごと塞ぐ。
        let engine = FastTransferEngine()
        activeEngine = engine
        defer {
            engine.close()
            if activeEngine === engine { activeEngine = nil }
        }
        let started = Date()
        let deadline = started.addingTimeInterval(duration)
        let phaseTargets = targets

        // ワーカーはメインアクターの外で回す（UI更新と競合させない）。
        let workers = (0..<4).map { index in
            Task.detached(priority: .userInitiated) {
                let target = phaseTargets[index % phaseTargets.count]
                var failures = 0
                while Date() < deadline, !Task.isCancelled, failures < 3 {
                    do {
                        if upload {
                            try await FastCom.uploadOnce(
                                target: target, counter: counter,
                                engine: engine, deadline: deadline
                            )
                        } else {
                            try await FastCom.downloadOnce(
                                target: target, counter: counter,
                                engine: engine, deadline: deadline
                            )
                        }
                        failures = 0
                        state.recordSuccess()
                    } catch is CancellationError {
                        break
                    } catch {
                        // 期限後・close後の中止は失敗として数えない
                        if Date() >= deadline || engine.isClosed { break }
                        failures += 1
                        state.recordFailure(error)
                        try? await Task.sleep(nanoseconds: 200_000_000)
                    }
                }
                state.recordFinished()
            }
        }

        var warmupBytes: Int64 = 0
        var warmupAt: TimeInterval = 0
        var warmupTaken = false
        var lastBytes: Int64 = 0
        var lastTime = Date()
        var lastProgressAt = started
        var lastProgressBytes: Int64 = 0
        var stallError: String?
        while Date() < deadline, !Task.isCancelled, gen == generation {
            try? await Task.sleep(nanoseconds: 200_000_000)
            let now = Date()
            let bytes = counter.value
            if bytes > lastProgressBytes {
                lastProgressBytes = bytes
                lastProgressAt = now
            }
            if !warmupTaken, now.timeIntervalSince(started) >= warmup {
                warmupBytes = bytes
                warmupAt = now.timeIntervalSince(started)
                warmupTaken = true
            }
            let dt = now.timeIntervalSince(lastTime)
            if dt > 0 {
                let instant = Double(max(0, bytes - lastBytes)) * 8 / dt / 1_000_000
                liveMbps = liveMbps == 0 ? instant : liveMbps * 0.6 + instant * 0.4
            }
            lastBytes = bytes
            lastTime = now
            let elapsed = now.timeIntervalSince(started)
            let base = upload ? 0.55 : 0.1
            progressFraction = base + min(1, elapsed / duration) * (upload ? 0.45 : 0.4)

            // 全ワーカーが失敗で終わっていたら、期限まで待たず理由を出す
            if state.finishedWorkers >= workers.count {
                break
            }
            // 通信が止まったままなら期限を待たず打ち切る（静かに止まらない）
            if now.timeIntervalSince(lastProgressAt) > 5 {
                stallError = bytes > 0
                    ? "通信が途中で止まりました（5秒間データが来ませんでした）"
                    : "サーバーからデータが来ませんでした（5秒間応答なし）"
                break
            }
        }
        workers.forEach { $0.cancel() }
        engine.close()
        // ワーカーの終了待ちにも上限を付ける。万一戻らなくても
        // ここで固まらず、集計かエラー表示へ進む。
        await Self.waitForWorkers(workers, timeout: 3)

        if Task.isCancelled || gen != generation { throw CancellationError() }
        if let stallError {
            throw FastComError.message(
                (upload ? "アップロード" : "ダウンロード") + "できませんでした: " + stallError
                + (state.lastFailureDescription.map { "（\($0)）" } ?? "")
            )
        }
        let total = counter.value
        let measuredBytes = warmupTaken ? total - warmupBytes : total
        let elapsed = min(duration, Date().timeIntervalSince(started))
        let measuredSeconds = warmupTaken ? max(0.1, elapsed - warmupAt) : max(0.1, elapsed)
        guard measuredBytes > 0, state.successes > 0 || total > 0 else {
            throw FastComError.message(
                (upload ? "アップロード" : "ダウンロード") + "できませんでした"
                + (state.lastFailureDescription.map { ": \($0)" }
                   ?? "（サーバーが応答しませんでした）")
            )
        }
        return Double(measuredBytes) * 8 / measuredSeconds / 1_000_000
    }

    private static func waitForWorkers(
        _ workers: [Task<Void, Never>], timeout: TimeInterval
    ) async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                for worker in workers { _ = await worker.value }
            }
            group.addTask {
                try? await Task.sleep(
                    nanoseconds: UInt64(timeout * 1_000_000_000)
                )
            }
            _ = await group.next()
            group.cancelAll()
        }
    }
}

// MARK: - Fast.com クライアント

struct FastTarget {
    let url: URL
    let label: String
}

enum FastComError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}

/// スレッド安全なバイトカウンタ。
final class ByteCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var bytes: Int64 = 0

    var value: Int64 {
        lock.lock()
        defer { lock.unlock() }
        return bytes
    }

    func add(_ delta: Int64) {
        lock.lock()
        bytes = max(0, bytes + delta)
        lock.unlock()
    }
}

/// 転送フェーズのワーカー状態（全滅・停滞の早期検出用）。
final class TransferState: @unchecked Sendable {
    private let lock = NSLock()
    private var finished = 0
    private var successCount = 0
    private var lastFailure: String?

    var finishedWorkers: Int {
        lock.lock(); defer { lock.unlock() }
        return finished
    }

    var successes: Int {
        lock.lock(); defer { lock.unlock() }
        return successCount
    }

    var lastFailureDescription: String? {
        lock.lock(); defer { lock.unlock() }
        return lastFailure
    }

    func recordFinished() {
        lock.lock(); finished += 1; lock.unlock()
    }

    func recordSuccess() {
        lock.lock(); successCount += 1; lock.unlock()
    }

    func recordFailure(_ error: Error) {
        lock.lock()
        lastFailure = error.localizedDescription
        lock.unlock()
    }
}

enum FastCom {
    /// 自作拡張と同じ既知トークン。古くなったら本体JSから取り直す。
    static let fallbackToken = "YXNkZmFzZGxmbnNkYWZoYXNkZmhrYWxm"
    static let rangeBytes = 26_214_400 // 25 MiB

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }()

    /// アップロード用ペイロード（使い回す）。
    static let uploadPayload = Data(count: rangeBytes)

    static func rangeURL(_ target: URL, bytes: Int) -> URL {
        var components = URLComponents(url: target, resolvingAgainstBaseURL: false)
        var path = components?.path ?? ""
        if path.hasSuffix("/") { path.removeLast() }
        components?.path = path + "/range/0-\(bytes)"
        var url = components?.url ?? target
        url = url.appendingQueryItem(name: "n", value: "\(Double.random(in: 0..<1))")
        return url
    }

    static func isFastTarget(_ url: URL) -> Bool {
        url.scheme == "https" && (url.host?.hasSuffix(".nflxvideo.net") ?? false)
    }

    static func discoverTargets() async throws -> [FastTarget] {
        do {
            return try await fetchTargets(token: fallbackToken)
        } catch {
            // トークンが回転していたら fast.com 本体から現在のものを取る
            let token = try await scrapeToken()
            if token == fallbackToken { throw error }
            return try await fetchTargets(token: token)
        }
    }

    private static func fetchTargets(token: String) async throws -> [FastTarget] {
        var components = URLComponents(string: "https://api.fast.com/netflix/speedtest/v2")!
        components.queryItems = [
            URLQueryItem(name: "https", value: "true"),
            URLQueryItem(name: "token", value: token),
            URLQueryItem(name: "urlCount", value: "5"),
        ]
        let (data, response) = try await session.data(from: components.url!)
        guard let http = response as? HTTPURLResponse else {
            throw FastComError.message("Fast.com から応答がありませんでした")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw FastComError.message("Fast.com のサーバー一覧取得に失敗しました（HTTP \(http.statusCode)）")
        }
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let rawTargets = object?["targets"] as? [[String: Any]] ?? []
        let targets: [FastTarget] = rawTargets.compactMap { raw in
            guard let urlString = raw["url"] as? String,
                  let url = URL(string: urlString),
                  isFastTarget(url) else { return nil }
            let location = raw["location"] as? [String: Any]
            let label = [location?["city"] as? String, location?["country"] as? String]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: ", ")
            return FastTarget(url: url, label: label.isEmpty ? "fast.com" : label)
        }
        guard !targets.isEmpty else {
            throw FastComError.message("Fast.com のサーバーが見つかりませんでした")
        }
        return targets
    }

    private static func scrapeToken() async throws -> String {
        let (pageData, _) = try await session.data(from: URL(string: "https://fast.com/")!)
        let html = String(decoding: pageData, as: UTF8.self)
        guard let bundle = firstMatch(in: html, pattern: #"app-[A-Za-z0-9_-]+\.js"#) else {
            throw FastComError.message("Fast.com のトークンを取得できませんでした")
        }
        let (scriptData, _) = try await session.data(
            from: URL(string: "https://fast.com/\(bundle)")!
        )
        let script = String(decoding: scriptData, as: UTF8.self)
        guard let token = firstMatch(in: script, pattern: #"token\s*:\s*"([^"]+)""#, group: 1) else {
            throw FastComError.message("Fast.com のトークンを取得できませんでした")
        }
        return token
    }

    private static func firstMatch(in text: String, pattern: String, group: Int = 0) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(
                in: text, range: NSRange(text.startIndex..., in: text)
              ),
              match.numberOfRanges > group,
              let range = Range(match.range(at: group), in: text) else {
            return nil
        }
        return String(text[range])
    }

    static func measurePing(target: FastTarget) async throws -> Double {
        var samples: [Double] = []
        var lastError: Error?
        let pingDeadline = Date().addingTimeInterval(8)
        for _ in 0..<5 {
            if Date() >= pingDeadline { break }
            if Task.isCancelled { throw CancellationError() }
            var request = URLRequest(url: rangeURL(target.url, bytes: 0))
            request.httpMethod = "HEAD"
            request.timeoutInterval = max(1, min(5, pingDeadline.timeIntervalSinceNow))
            let started = Date()
            do {
                let (_, response) = try await session.data(for: request)
                if let http = response as? HTTPURLResponse,
                   (200..<300).contains(http.statusCode) {
                    samples.append(Date().timeIntervalSince(started) * 1000)
                } else if let http = response as? HTTPURLResponse {
                    lastError = FastComError.message("Ping に失敗しました（HTTP \(http.statusCode)）")
                }
            } catch {
                lastError = error
            }
        }
        guard let best = samples.min() else {
            throw lastError ?? FastComError.message("Ping に失敗しました")
        }
        return best
    }

    static func downloadOnce(
        target: FastTarget, counter: ByteCounter,
        engine: FastTransferEngine, deadline: Date
    ) async throws {
        if engine.isClosed || Date() >= deadline { throw CancellationError() }
        var request = URLRequest(url: rangeURL(target.url, bytes: rangeBytes))
        // 期限を大きく超えて待たない（期限＋2秒で必ず戻る）
        request.timeoutInterval = max(2, deadline.timeIntervalSinceNow + 2)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let status = try await engine.download(request: request, counter: counter)
        guard (200..<300).contains(status) else {
            throw FastComError.message("ダウンロードに失敗しました（HTTP \(status)）")
        }
    }

    static func uploadOnce(
        target: FastTarget, counter: ByteCounter,
        engine: FastTransferEngine, deadline: Date
    ) async throws {
        if engine.isClosed || Date() >= deadline { throw CancellationError() }
        var request = URLRequest(url: rangeURL(target.url, bytes: rangeBytes))
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = max(2, deadline.timeIntervalSinceNow + 2)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let payload = uploadPayload
        let status = try await engine.upload(request: request, data: payload, counter: counter)
        guard (200..<300).contains(status) else {
            throw FastComError.message("アップロードに失敗しました（HTTP \(status)）")
        }
    }
}

extension URL {
    func appendingQueryItem(name: String, value: String) -> URL {
        var components = URLComponents(url: self, resolvingAgainstBaseURL: false)
        var items = components?.queryItems ?? []
        items.append(URLQueryItem(name: name, value: value))
        components?.queryItems = items
        return components?.url ?? self
    }
}

/// 転送エンジン。受信（didReceive data）と送信（didSendBodyData）の
/// 実バイトを数える。エラー応答の分は数えない。
/// フェーズごとに作り、close() で新規開始を塞いで実行中も止める。
/// SwiftタスクのキャンセルもURLSessionタスクへ伝播させる。
final class FastTransferEngine: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var continuations: [Int: CheckedContinuation<Int, Error>] = [:]
    private var lastSent: [Int: Int64] = [:]
    private var counted: [Int: Int64] = [:]
    private var counters: [Int: ByteCounter] = [:]
    private var tasks: [Int: URLSessionTask] = [:]
    private var statuses: [Int: Int] = [:]
    private var closed = false
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 15
        config.waitsForConnectivity = false
        config.httpMaximumConnectionsPerHost = 8
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    var isClosed: Bool {
        lock.lock(); defer { lock.unlock() }
        return closed
    }

    /// 以後の新規リクエストを拒否し、実行中のタスクを全部止める。
    func close() {
        lock.lock()
        closed = true
        let current = Array(tasks.values)
        lock.unlock()
        current.forEach { $0.cancel() }
    }

    func upload(request: URLRequest, data: Data, counter: ByteCounter) async throws -> Int {
        try await perform(counter: counter) { self.session.uploadTask(with: request, from: data) }
    }

    func download(request: URLRequest, counter: ByteCounter) async throws -> Int {
        try await perform(counter: counter) { self.session.dataTask(with: request) }
    }

    private func perform(
        counter: ByteCounter,
        makeTask: () -> URLSessionTask
    ) async throws -> Int {
        if isClosed || Task.isCancelled { throw CancellationError() }
        let taskBox = TaskBox()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let task = makeTask()
                taskBox.set(task)
                lock.lock()
                if closed {
                    lock.unlock()
                    continuation.resume(throwing: CancellationError())
                    return
                }
                continuations[task.taskIdentifier] = continuation
                counters[task.taskIdentifier] = counter
                tasks[task.taskIdentifier] = task
                lock.unlock()
                if Task.isCancelled {
                    task.cancel()
                } else {
                    task.resume()
                }
            }
        } onCancel: {
            taskBox.cancel()
        }
    }

    /// キャンセル伝播用にタスク参照を保持する箱。
    private final class TaskBox: @unchecked Sendable {
        private let lock = NSLock()
        private var task: URLSessionTask?
        private var cancelRequested = false

        func set(_ task: URLSessionTask) {
            lock.lock()
            self.task = task
            let shouldCancel = cancelRequested
            lock.unlock()
            if shouldCancel { task.cancel() }
        }

        func cancel() {
            lock.lock()
            cancelRequested = true
            let current = task
            lock.unlock()
            current?.cancel()
        }
    }

    func urlSession(
        _ session: URLSession, dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        if let http = response as? HTTPURLResponse {
            lock.lock()
            statuses[dataTask.taskIdentifier] = http.statusCode
            lock.unlock()
            // エラー応答の本文は数えない。自分で止めた分は
            // didCompleteWithError 側でステータスとして返す。
            if !(200..<300).contains(http.statusCode) {
                completionHandler(.cancel)
                return
            }
        }
        completionHandler(.allow)
    }

    func urlSession(
        _ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data
    ) {
        lock.lock()
        let status = statuses[dataTask.taskIdentifier]
        guard status == nil || (200..<300).contains(status!) else {
            lock.unlock()
            return
        }
        counted[dataTask.taskIdentifier, default: 0] += Int64(data.count)
        let counter = counters[dataTask.taskIdentifier]
        lock.unlock()
        counter?.add(Int64(data.count))
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        // 本家と同じく、検証済み宛先（https の *.nflxvideo.net）以外へは
        // リダイレクトを追わない。
        if let url = request.url, FastCom.isFastTarget(url) {
            completionHandler(request)
        } else {
            completionHandler(nil)
        }
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64, totalBytesExpectedToSend: Int64
    ) {
        lock.lock()
        let previous = lastSent[task.taskIdentifier] ?? 0
        let delta = max(0, totalBytesSent - previous)
        lastSent[task.taskIdentifier] = totalBytesSent
        counted[task.taskIdentifier, default: 0] += delta
        let counter = counters[task.taskIdentifier]
        lock.unlock()
        counter?.add(delta)
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        lock.lock()
        let continuation = continuations.removeValue(forKey: task.taskIdentifier)
        let counter = counters.removeValue(forKey: task.taskIdentifier)
        let sent = counted.removeValue(forKey: task.taskIdentifier) ?? 0
        let recordedStatus = statuses.removeValue(forKey: task.taskIdentifier)
        lastSent.removeValue(forKey: task.taskIdentifier)
        tasks.removeValue(forKey: task.taskIdentifier)
        lock.unlock()

        let status = recordedStatus
            ?? (task.response as? HTTPURLResponse)?.statusCode ?? -1
        if let error {
            // エラー応答を自分で止めた場合は、キャンセルではなく
            // HTTPステータスとして返す（理由が画面に出る）。
            if !(200..<300).contains(status), status > 0,
               (error as NSError).code == NSURLErrorCancelled {
                counter?.add(-sent)
                continuation?.resume(returning: status)
                return
            }
            // 中止・失敗の分は数えない。ただし計測終了時の中止でも
            // 転送済み分まで消すと過小になるため、HTTP応答が無い
            // 失敗だけ差し引く（拡張の onabort と同じ扱い）。
            if (error as NSError).code != NSURLErrorCancelled {
                counter?.add(-sent)
            }
            continuation?.resume(throwing: error)
        } else {
            if !(200..<300).contains(status) {
                counter?.add(-sent)
            }
            continuation?.resume(returning: status)
        }
    }
}
