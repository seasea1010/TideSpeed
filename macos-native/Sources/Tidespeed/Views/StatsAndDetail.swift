import AppKit
import SwiftUI

// 統計（本家 StatsPage）とタスク詳細（本家 TaskDrawer 相当）。
// 統計はタスク一覧から集計し、詳細はエンジンの stats API も読む。

struct StatsView: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    @Environment(\.dismiss) private var dismiss

    private var totalDownloaded: Int64 {
        state.tasks.reduce(0) { $0 + $1.progress.downloaded }
    }
    private var totalUploaded: Int64 {
        state.tasks.reduce(0) { $0 + $1.progress.uploaded }
    }
    private var completedCount: Int { state.tasks.filter { $0.status == .done }.count }
    private var failedCount: Int { state.tasks.filter { $0.status == .error }.count }
    private var activeCount: Int { state.tasks.filter { $0.status.isActive }.count }

    var body: some View {
        ZStack {
            AmbientBackground()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("ダウンロード統計")
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Button("閉じる") { dismiss() }
                        .glassButton()
                        .keyboardShortcut(.cancelAction)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    statCard(title: "タスク総数", value: "\(state.tasks.count) 件")
                    statCard(title: "ダウンロード中", value: "\(activeCount) 件")
                    statCard(title: "完了", value: "\(completedCount) 件")
                    statCard(title: "失敗", value: "\(failedCount) 件")
                    statCard(title: "合計ダウンロード", value: Format.bytes(totalDownloaded))
                    statCard(title: "合計アップロード", value: Format.bytes(totalUploaded))
                    statCard(title: "現在の下り速度", value: Format.speed(state.totalSpeed))
                    statCard(title: "現在の上り速度", value: Format.speed(state.totalUploadSpeed))
                }
                Spacer()
            }
            .padding(24)
        }
        .frame(width: 560, height: 440)
    }

    private func statCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textMuted)
            Text(value)
                .font(.system(size: 20, weight: .bold).monospacedDigit())
                .foregroundStyle(palette.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard(cornerRadius: 14)
    }
}

struct TaskDetailView: View {
    @ObservedObject var state: AppState
    let task: DownloadTask
    let palette: TPalette
    @Environment(\.dismiss) private var dismiss

    @State private var tagsText = ""
    @State private var urlText = ""
    @State private var statsText = ""
    @State private var vtResult: String?
    @State private var busy = false

    private var current: DownloadTask {
        state.tasks.first { $0.id == task.id } ?? task
    }

    var body: some View {
        ZStack {
            AmbientBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(current.displayName)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                                .textSelection(.enabled)
                            Text(current.status.label)
                                .font(.system(size: 13))
                                .foregroundStyle(palette.textSecondary)
                        }
                        Spacer()
                        Button("閉じる") { dismiss() }
                            .glassButton()
                            .keyboardShortcut(.cancelAction)
                    }

                    detailCard(title: "情報") {
                        infoRow("サイズ", current.totalSize > 0
                                ? Format.bytes(current.totalSize) : "サイズ不明")
                        infoRow("ダウンロード済み", Format.bytes(current.progress.downloaded))
                        infoRow("速度", Format.speed(current.progress.speed))
                        infoRow("保存先", current.filePath)
                        if let proto = current.protocol, !proto.isEmpty {
                            infoRow("プロトコル", proto.uppercased())
                        }
                        if let error = current.error, current.status == .error {
                            infoRow("エラー", error.detail.isEmpty ? error.code : error.detail)
                        }
                    }

                    if let files = current.meta.res?.files, !files.isEmpty {
                        detailCard(title: "ファイル（\(files.count) 件）") {
                            ForEach(Array(files.enumerated()), id: \.offset) { _, file in
                                HStack(spacing: 10) {
                                    Text(file.name)
                                        .font(.system(size: 13))
                                        .foregroundStyle(palette.textPrimary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer(minLength: 0)
                                    Text(Format.bytes(file.size))
                                        .font(.system(size: 12).monospacedDigit())
                                        .foregroundStyle(palette.textMuted)
                                }
                            }
                        }
                    }

                    detailCard(title: "タグ") {
                        HStack(spacing: 8) {
                            TextField("カンマ区切りで入力", text: $tagsText)
                                .textFieldStyle(.plain)
                                .glassField()
                            Button("保存") {
                                let tags = tagsText.split(separator: ",").map {
                                    $0.trimmingCharacters(in: .whitespaces)
                                }.filter { !$0.isEmpty }
                                Task { await state.setTaskTags(id: current.id, tags: tags) }
                            }
                            .glassButton(prominent: true)
                        }
                    }

                    detailCard(title: "URLを更新") {
                        HStack(spacing: 8) {
                            TextField("新しいURL", text: $urlText)
                                .textFieldStyle(.plain)
                                .glassField()
                            Button("更新") {
                                let url = urlText.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !url.isEmpty else { return }
                                Task { await state.updateTaskURL(id: current.id, url: url) }
                            }
                            .glassButton()
                            .disabled(urlText.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }

                    detailCard(title: "操作") {
                        HStack(spacing: 8) {
                            if current.canPause {
                                Button("一時停止") {
                                    Task { await state.pause(id: current.id) }
                                }
                                .glassButton()
                            }
                            if current.canResume {
                                Button(current.status == .error ? "再試行" : "再開") {
                                    Task { await state.resume(id: current.id) }
                                }
                                .glassButton(prominent: true)
                            }
                            Button("開く") {
                                NSWorkspace.shared.open(URL(fileURLWithPath: current.filePath))
                            }
                            .glassButton()
                            Button("Finderで表示") {
                                let url = URL(fileURLWithPath: current.filePath)
                                if FileManager.default.fileExists(atPath: current.filePath) {
                                    NSWorkspace.shared.activateFileViewerSelecting([url])
                                } else {
                                    NSWorkspace.shared.open(url.deletingLastPathComponent())
                                }
                            }
                            .glassButton()
                            Button(busy ? "照会中…" : "VirusTotalでスキャン") {
                                scanVirusTotal()
                            }
                            .glassButton()
                            .disabled(busy)
                        }
                        if let vtResult {
                            Text(vtResult)
                                .font(.system(size: 12))
                                .foregroundStyle(palette.textSecondary)
                                .textSelection(.enabled)
                        }
                    }

                    if !statsText.isEmpty {
                        detailCard(title: "統計") {
                            Text(statsText)
                                .font(.system(size: 11).monospaced())
                                .foregroundStyle(palette.textSecondary)
                                .textSelection(.enabled)
                        }
                    }
                }
                .padding(24)
            }
        }
        .frame(width: 620, height: 640)
        .onAppear {
            tagsText = current.tags.joined(separator: ", ")
            urlText = current.meta.req.url
        }
        .task {
            let stats = await state.taskStats(id: task.id)
            if !stats.isEmpty,
               let data = try? JSONSerialization.data(
                   withJSONObject: stats, options: [.prettyPrinted, .sortedKeys]
               ) {
                statsText = String(decoding: data, as: UTF8.self)
            }
        }
    }

    private func detailCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(palette.textPrimary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard(cornerRadius: 14)
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textMuted)
                .frame(width: 110, alignment: .leading)
            Text(value)
                .font(.system(size: 13))
                .foregroundStyle(palette.textPrimary)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
    }

    private func scanVirusTotal() {
        busy = true
        Task {
            do {
                let report = try await state.scanTaskVirusTotal(id: current.id, upload: false)
                vtResult = VirusTotalSummary.text(from: report)
            } catch {
                vtResult = "VirusTotalの照会に失敗しました: \(error.localizedDescription)"
            }
            busy = false
        }
    }
}
