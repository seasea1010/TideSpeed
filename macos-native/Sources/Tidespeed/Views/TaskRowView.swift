import AppKit
import SwiftUI

// タスク1件分のガラスカード。
// 名前・サイズ・進捗・速度・残り時間・状態・操作ボタンを全部このカードに載せる。

struct TaskRowView: View {
    @ObservedObject var state: AppState
    let task: DownloadTask

    @State private var showDeleteConfirm = false
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            progressBar
            metaLine
            if let error = task.error, task.status == .error {
                Label(error.detail.isEmpty ? error.code : error.detail, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }
            actions
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 18, interactive: true)
        .contextMenu { contextMenuItems }
        .confirmationDialog(
            "このタスクを削除しますか？",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("タスクを削除", role: .destructive) {
                Task { await state.delete(id: task.id, force: false) }
            }
            Button("ファイルも一緒に削除", role: .destructive) {
                Task { await state.delete(id: task.id, force: true) }
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text(task.name)
        }
    }

    // MARK: - 上段（アイコン・名前・状態）

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: fileIconName)
                .font(.system(size: 18))
                .foregroundStyle(task.status.tidespeedColor)
                .frame(width: 40, height: 40)
                .glassDisc(tint: task.status.tidespeedColor.opacity(0.30))

            VStack(alignment: .leading, spacing: 2) {
                Text(task.name.isEmpty ? "名前なし" : task.name)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                GlassPillLabel(
                    title: task.status.tidespeedLabel,
                    systemImage: task.status.tidespeedIcon,
                    tint: task.status.tidespeedColor
                )
                if task.totalSize > 0 {
                    Text("\(Int((task.fraction * 100).rounded()))%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var subtitle: String {
        var parts: [String] = []
        if let proto = task.protocol, !proto.isEmpty {
            parts.append(proto.uppercased())
        }
        if task.totalSize > 0 {
            parts.append(Format.bytes(task.totalSize))
        } else {
            parts.append("サイズ不明")
        }
        if let files = task.meta.res?.files, files.count > 1 {
            parts.append("\(files.count) ファイル")
        }
        return parts.joined(separator: " ・ ")
    }

    private var fileIconName: String {
        let ext = (task.name as NSString).pathExtension.lowercased()
        switch ext {
        case "zip", "rar", "7z", "tar", "gz", "xz", "bz2", "dmg", "iso", "pkg":
            return "archivebox.fill"
        case "png", "jpg", "jpeg", "gif", "webp", "heic", "bmp", "svg":
            return "photo.fill"
        case "mp4", "mov", "mkv", "avi", "webm", "m4v":
            return "film.fill"
        case "mp3", "m4a", "flac", "wav", "aac", "ogg":
            return "music.note"
        case "pdf":
            return "doc.richtext.fill"
        case "app", "exe", "msi":
            return "app.fill"
        default:
            if (task.protocol ?? "").lowercased().contains("magnet") || ext == "torrent" {
                return "link"
            }
            return "arrow.down.doc.fill"
        }
    }

    // MARK: - 進捗バー

    @ViewBuilder
    private var progressBar: some View {
        if task.totalSize > 0 {
            ProgressView(value: min(max(task.fraction, 0), 1))
                .progressViewStyle(.linear)
                .tint(task.status.tidespeedColor)
        } else if task.status == .running {
            // サイズ不明のときは不定形バー
            ProgressView()
                .progressViewStyle(.linear)
                .tint(task.status.tidespeedColor)
        } else {
            ProgressView(value: 0)
                .progressViewStyle(.linear)
                .tint(task.status.tidespeedColor)
        }
    }

    // MARK: - 数字の行（ダウンロード済み・速度・残り時間）

    private var metaLine: some View {
        HStack(spacing: 14) {
            Label(
                task.totalSize > 0
                    ? "\(Format.bytes(task.progress.downloaded)) / \(Format.bytes(task.totalSize))"
                    : Format.bytes(task.progress.downloaded),
                systemImage: "arrow.down.circle"
            )
            if task.status == .running {
                Label(Format.speed(task.progress.speed), systemImage: "speedometer")
                if task.totalSize > 0, task.progress.speed > 0 {
                    Label(
                        "残り \(Format.eta(remaining: max(task.totalSize - task.progress.downloaded, 0), speed: task.progress.speed))",
                        systemImage: "clock"
                    )
                }
            }
            if task.progress.uploaded > 0 || task.progress.uploadSpeed > 0 {
                Label(
                    "\(Format.bytes(task.progress.uploaded))（\(Format.speed(task.progress.uploadSpeed))）",
                    systemImage: "arrow.up.circle"
                )
            }
            Spacer(minLength: 0)
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    // MARK: - 操作ボタン

    private var canPause: Bool {
        task.status == .running || task.status == .wait || task.status == .ready
    }

    private var canResume: Bool {
        task.status == .pause || task.status == .error
    }

    private var actions: some View {
        GlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                if canPause {
                    Button {
                        Task { await state.pause(id: task.id) }
                    } label: {
                        Label("一時停止", systemImage: "pause.fill")
                    }
                    .glassButton()
                }
                if canResume {
                    Button {
                        Task { await state.resume(id: task.id) }
                    } label: {
                        Label(task.status == .error ? "再試行" : "再開", systemImage: "play.fill")
                    }
                    .glassButton(prominent: true)
                }
                Button {
                    revealInFinder()
                } label: {
                    Label("Finderで表示", systemImage: "folder")
                }
                .glassButton()

                Button {
                    copyPath()
                } label: {
                    Label(copied ? "コピーしました" : "パスをコピー",
                          systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .glassButton()

                Spacer(minLength: 0)

                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    Label("削除", systemImage: "trash")
                        .foregroundStyle(.red)
                }
                .glassButton()
            }
        }
        .font(.callout)
    }

    @ViewBuilder
    private var contextMenuItems: some View {
        if canPause {
            Button {
                Task { await state.pause(id: task.id) }
            } label: {
                Label("一時停止", systemImage: "pause.fill")
            }
        }
        if canResume {
            Button {
                Task { await state.resume(id: task.id) }
            } label: {
                Label(task.status == .error ? "再試行" : "再開", systemImage: "play.fill")
            }
        }
        Divider()
        Button {
            revealInFinder()
        } label: {
            Label("Finderで表示", systemImage: "folder")
        }
        Button {
            copyPath()
        } label: {
            Label("パスをコピー", systemImage: "doc.on.doc")
        }
        Divider()
        Button(role: .destructive) {
            showDeleteConfirm = true
        } label: {
            Label("削除…", systemImage: "trash")
        }
    }

    // MARK: - Finder / クリップボード

    private func revealInFinder() {
        let url = URL(fileURLWithPath: task.filePath)
        if FileManager.default.fileExists(atPath: task.filePath) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            // まだファイルが無いときは保存先フォルダを開く
            let dir = url.deletingLastPathComponent()
            NSWorkspace.shared.open(dir)
        }
    }

    private func copyPath() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(task.filePath, forType: .string)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}

// MARK: - 状態の表示名・色・アイコン
// コア側と名前がぶつからないよう tidespeed 接頭辞＋private にしてある。

private extension TaskStatus {
    var tidespeedLabel: String {
        switch self {
        case .ready: return "準備中"
        case .running: return "ダウンロード中"
        case .pause: return "一時停止中"
        case .wait: return "待機中"
        case .error: return "失敗"
        case .done: return "完了"
        }
    }

    var tidespeedIcon: String {
        switch self {
        case .ready: return "hourglass"
        case .running: return "arrow.down"
        case .pause: return "pause.fill"
        case .wait: return "clock"
        case .error: return "exclamationmark.triangle.fill"
        case .done: return "checkmark"
        }
    }

    var tidespeedColor: Color {
        switch self {
        case .ready: return .secondary
        case .running: return .accentColor
        case .pause: return .orange
        case .wait: return .secondary
        case .error: return .red
        case .done: return .green
        }
    }
}
