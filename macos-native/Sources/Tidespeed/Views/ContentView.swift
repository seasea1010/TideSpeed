import SwiftUI

// メイン画面。NavigationSplitView で、サイドバーもツールバーもタスクカードも全部ガラス。
// App 側では .environmentObject(state) で AppState を渡す前提（設定画面も同じ）。

enum SidebarFilter: String, CaseIterable, Identifiable {
    case active
    case done
    case error

    var id: String { rawValue }

    var title: String {
        switch self {
        case .active: return "ダウンロード中"
        case .done: return "完了"
        case .error: return "失敗"
        }
    }

    var systemImage: String {
        switch self {
        case .active: return "arrow.down.circle.fill"
        case .done: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        }
    }

    var emptyTitle: String {
        switch self {
        case .active: return "ダウンロード中のタスクはありません"
        case .done: return "完了したタスクはありません"
        case .error: return "失敗したタスクはありません"
        }
    }

    func matches(_ task: DownloadTask) -> Bool {
        switch self {
        case .active:
            return task.status == .ready || task.status == .running
                || task.status == .pause || task.status == .wait
        case .done:
            return task.status == .done
        case .error:
            return task.status == .error
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var state: AppState

    @State private var selection: SidebarFilter? = .active
    @State private var searchText = ""
    @State private var showCreateTask = false

    private var filter: SidebarFilter { selection ?? .active }

    private var filteredTasks: [DownloadTask] {
        let byFilter = state.tasks.filter { filter.matches($0) }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return byFilter }
        return byFilter.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    private var runningCount: Int {
        state.tasks.filter { $0.status == .running }.count
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 200, ideal: 232, max: 300)
        } detail: {
            detail
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 880, minHeight: 560)
        .searchable(text: $searchText, prompt: "タスクを検索")
        .toolbar { toolbarContent }
        .sheet(isPresented: $showCreateTask) {
            CreateTaskView(state: state, initialURL: state.pendingCreateURL ?? "")
        }
        .onChange(of: state.pendingCreateURL) { pending in
            if pending != nil {
                showCreateTask = true
            }
        }
        .onChange(of: showCreateTask) { showing in
            if !showing {
                state.pendingCreateURL = nil
            }
        }
    }

    // MARK: - サイドバー

    private var sidebar: some View {
        List(selection: $selection) {
            Section {
                ForEach(SidebarFilter.allCases) { item in
                    Label(item.title, systemImage: item.systemImage)
                        .badge(state.tasks.filter { item.matches($0) }.count)
                        .tag(item)
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background {
            ZStack {
                AmbientBackground()
                Color.clear.glassBackdrop()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            speedCard
                .padding(12)
        }
        .navigationTitle("Tidespeed")
    }

    /// サイドバー下部の合計速度カード（ガラス）。
    private var speedCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("合計速度", systemImage: "speedometer")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(Format.speed(state.totalSpeed))
                .font(.title3.weight(.semibold).monospacedDigit())
            Text(runningCount > 0 ? "\(runningCount) 件ダウンロード中" : "ダウンロード中のタスクなし")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .glassCard(cornerRadius: 16)
    }

    // MARK: - ツールバー

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                Task { await state.pauseAll() }
            } label: {
                Label("全部一時停止", systemImage: "pause.fill")
            }
            .glassButton()
            .disabled(!state.isReady || runningCount == 0)
            .help("ダウンロード中のタスクを全部一時停止")

            Button {
                Task { await state.resumeAll() }
            } label: {
                Label("全部再開", systemImage: "play.fill")
            }
            .glassButton()
            .disabled(!state.isReady || state.tasks.isEmpty)
            .help("一時停止中のタスクを全部再開")

            Button {
                showCreateTask = true
            } label: {
                Label("タスクを作成", systemImage: "plus")
            }
            .glassButton(prominent: true)
            .disabled(!state.isReady)
            .keyboardShortcut("n", modifiers: .command)
            .help("新しいダウンロードを作成（⌘N）")
        }
    }

    // MARK: - 詳細（一覧）

    private var detail: some View {
        ZStack {
            AmbientBackground()

            if let startupError = state.startupError {
                startupErrorCard(startupError)
            } else if !state.isReady {
                loadingCard
            } else if filteredTasks.isEmpty {
                emptyCard
            } else {
                taskList
            }
        }
        .navigationTitle(filter.title)
        .overlay(alignment: .bottom) {
            if let lastError = state.lastError, !lastError.isEmpty {
                errorBanner(lastError)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state.lastError)
    }

    private var taskList: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(filteredTasks) { task in
                    TaskRowView(state: state, task: task)
                }
            }
            .padding(16)
        }
    }

    private var loadingCard: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
            Text("Tidespeed を起動しています…")
                .font(.headline)
            Text("ダウンロードエンジンの準備ができたら一覧が表示されます")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(28)
        .glassCard(cornerRadius: 22)
    }

    private func startupErrorCard(_ message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 34))
                .foregroundStyle(.red)
            Text("起動できませんでした")
                .font(.headline)
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
        }
        .padding(28)
        .frame(maxWidth: 460)
        .glassCard(cornerRadius: 22, tint: Color.red.opacity(0.25))
    }

    private var emptyCard: some View {
        VStack(spacing: 14) {
            Image(systemName: searchText.isEmpty ? filter.systemImage : "magnifyingglass")
                .font(.system(size: 34))
                .foregroundStyle(.secondary)
            Text(searchText.isEmpty ? filter.emptyTitle : "「\(searchText)」に合うタスクはありません")
                .font(.headline)
            if filter == .active, searchText.isEmpty {
                Button {
                    showCreateTask = true
                } label: {
                    Label("タスクを作成", systemImage: "plus")
                }
                .glassButton(prominent: true)
            }
        }
        .padding(28)
        .glassCard(cornerRadius: 22)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.callout)
                .lineLimit(2)
            Spacer(minLength: 8)
            Button {
                state.lastError = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .frame(width: 24, height: 24)
                    .glassDisc(interactive: true)
            }
            .buttonStyle(.plain)
            .help("閉じる")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: 640)
        .glassCard(cornerRadius: 16, tint: Color.red.opacity(0.25))
    }
}
