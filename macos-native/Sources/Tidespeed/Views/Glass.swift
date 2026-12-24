import SwiftUI

// Liquid Glass 統一の基盤。
// macOS 26 では純正の glassEffect / GlassEffectContainer / .glass ボタンスタイル、
// 26 未満では ultraThinMaterial へフォールバックする（deployment target 13.0）。
//
// 使い方の約束:
// - glassCard は「中身のパディングや frame を付けた後」に付ける。
//   glassEffect はビューの bounds にアンカーされるため、順番を逆にすると
//   ガラス面が中身より小さくなる。
// - 近くに並ぶガラス要素（ボタン群など）は GlassGroup で包む。
//   ガラスは他のガラスをサンプルできないので、まとめて描画させるのが純正の作法。
// - 背景はほぼ無彩色のまま。ガラスは背後の色と光を拾う素材なので、
//   背景自体を染めると壁紙みたいになってしまう（WWDC25「Meet Liquid Glass」:
//   ティントは主操作だけ、色はコンテンツ層に置く）。
// - 影・縁の光・屈折（lensing）は純正ガラスが背後に応じて自動調整する。
//   自前で影や輪郭線を足すと二重になって板っぽく浮くので足さない。
// - ティントは不透明度を下げた色を渡さない。色そのものを渡すと、
//   システムが背後の明るさに合わせて色調を生成する（色付きガラスと同じ仕組み）。
// - ガラスの上にガラスを重ねない。ペイン（レール／フィルタ）は1枚のガラス面で、
//   その上の選択ピルだけが操作要素としてガラスになる。バッジ等の小物は
//   塗りと透明度で示す。

// MARK: - ガラスの組み立て（macOS 26 専用）

@available(macOS 26.0, *)
private func tidespeedGlass(tint: Color?, interactive: Bool) -> Glass {
    var glass = Glass.regular
    if let tint {
        glass = glass.tint(tint)
    }
    return glass.interactive(interactive)
}

// MARK: - View 拡張

extension View {

    /// カード型のガラス面。タスクカード、セクション、ダイアログ風カードなど。
    /// 角丸は呼び出し側の指定をそのまま連続角丸で使う。同心円の考え方
    /// （内側の半径 = 外側の半径 − 余白）に沿うため、勝手に膨らませない。
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 16, interactive: Bool = false, tint: Color? = nil) -> some View {
        let radius = cornerRadius
        if #available(macOS 26.0, *) {
            glassEffect(
                tidespeedGlass(tint: tint, interactive: interactive),
                in: RoundedRectangle(cornerRadius: radius, style: .continuous)
            )
            // 内側要素の角丸を同心円で解決できるよう、コンテナ形状を宣言する
            // （公式ドキュメント: 形状を他の丸みのある要素と揃える）。
            .containerShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay { glassRim(cornerRadius: radius) }
                .shadow(color: Color.black.opacity(0.22), radius: 20, x: 0, y: 8)
        }
    }

    /// material フォールバック（macOS 26 未満）専用の、ごく薄い縁。
    /// 純正ガラスでは縁の光は屈折とスペキュラが作るので線は描かない。
    /// 白い輪郭線を引くとボタン全部が縁取りされて浮いて見える。
    private func glassRim(cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.28),
                        Color.white.opacity(0.06),
                        Color.black.opacity(0.10),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1
            )
            .allowsHitTesting(false)
    }

    /// カプセル型のガラス面。状態ピル、バッジ、小さい浮遊ラベルなど。
    @ViewBuilder
    func glassPill(interactive: Bool = false, tint: Color? = nil) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(
                tidespeedGlass(tint: tint, interactive: interactive),
                in: Capsule()
            )
        } else {
            background(.ultraThinMaterial, in: Capsule())
                .overlay {
                    Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                }
                .shadow(color: Color.black.opacity(0.14), radius: 8, x: 0, y: 3)
        }
    }

    /// 円形のガラス面。アイコンを載せる円盤など。
    @ViewBuilder
    func glassDisc(interactive: Bool = false, tint: Color? = nil) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(
                tidespeedGlass(tint: tint, interactive: interactive),
                in: Circle()
            )
        } else {
            background(.ultraThinMaterial, in: Circle())
                .overlay {
                    Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                }
        }
    }

    /// コンテンツ層のカード。公式ドキュメントでは Liquid Glass は
    /// 操作・ナビゲーション層の素材で、コンテンツ層は標準マテリアル。
    /// セクションや統計カード等の「読む面」はこちらを使い、
    /// ガラスは浮遊する操作要素に限定する（使いすぎない）。
    func contentCard(cornerRadius: CGFloat = 14) -> some View {
        background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    /// カスタムバーの下をコンテンツがスクロールするときの
    /// スクロールエッジエフェクト（公式ドキュメント推奨）。
    /// macOS 26 未満では何もしない。
    @ViewBuilder
    func softScrollEdgeTop() -> some View {
        if #available(macOS 26.0, *) {
            scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }

    /// ボタンをガラスにする。prominent は主操作（作成、再開など）用。
    @ViewBuilder
    func glassButton(prominent: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            if prominent {
                buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
            } else {
                buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
            }
        } else {
            if prominent {
                buttonStyle(.borderedProminent)
            } else {
                buttonStyle(.bordered)
            }
        }
    }

    /// 入力欄のガラス化。TextField には .textFieldStyle(.plain) を付けた上で使う。
    func glassField(cornerRadius: CGFloat = 10) -> some View {
        padding(.horizontal, 14)
            .padding(.vertical, 9)
            .glassPill(interactive: true)
    }

    /// 選択状態のガラスカプセル（iOSのタブバー選択ピルの質感）。
    /// iOSの選択ピルは色付きではなく無彩色のガラスで、文字色で状態を示す。
    /// ティントは主操作だけに使うのが公式の作法なので、ここでは付けない。
    /// active でなければ素のまま（ガラスを重ねない）。
    @ViewBuilder
    func glassSelection(active: Bool, tint: Color) -> some View {
        if active {
            glassPill(interactive: true)
        } else {
            self
        }
    }
}

// MARK: - ガラスのグループ

/// 近くに並ぶガラス要素をまとめて描画させる入れ物。
/// macOS 26 では GlassEffectContainer、26 未満ではただの中身。
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat?
    let content: Content

    init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

// MARK: - 背景（ガラスが映える地）

/// ウィンドウやシートの地。本家 AppGlassBackdrop と同じ考え方で、
/// 地はパレットの bg（ほぼ無彩色）そのまま、そこへブランド色の
/// ごく薄い色だまり（シアン／ブランド緑／濃紺）だけを置いて、
/// ガラスが拾う色を作る。紫やピンクのグラデーションにはしない。
struct AmbientBackground: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = TPalette(dark: colorScheme == .dark, themeColorKey: state.themeColorKey)
        let dark = palette.dark
        ZStack {
            palette.bg
            // 地を少し持ち上げる薄い光。真っ黒な地の上では
            // 純正ガラスも不透明な板に見えてしまうため。
            LinearGradient(
                colors: dark
                    ? [Color.white.opacity(0.03), Color.clear, Color.black.opacity(0.05)]
                    : [Color.white.opacity(0.35), Color.clear, Color.black.opacity(0.02)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            // 地は無彩色のまま染めない（Apple Music実機の質感）。
            // ガラスは浮遊する操作要素に使い、コンテンツ面は落ち着いた無彩色。
        }
        .clipped()
        .ignoresSafeArea()
    }

}

/// 主操作ボタン。ブランド色の半透明ガラスカプセル。
struct PrimaryActionButtonStyle: ButtonStyle {
    let palette: TPalette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(palette.brand)
            .padding(.horizontal, 20)
            .frame(height: 44)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.7),
                       value: configuration.isPressed)
        if #available(macOS 26.0, *) {
            // 主ボタンは中立グレーのガラスカプセル＋アクセント色の文字
            // （Apple Musicの再生ボタンと同じ質感）。面を色で染めない。
            label.glassEffect(
                .regular.interactive(),
                in: Capsule()
            )
        } else {
            label.background(
                palette.surfaceSoft.opacity(configuration.isPressed ? 0.75 : 0.90),
                in: Capsule()
            )
        }
    }
}

// MARK: - ガラスセクション

/// 見出し付きのガラスカード。設定や作成シートの各セクションに使う。
/// 中身の行は素のまま置く（ガラスの上にガラスの板を重ねないため）。
struct GlassSection<Content: View>: View {
    let title: String
    var systemImage: String?
    let content: Content

    init(_ title: String, systemImage: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let systemImage {
                Label(title, systemImage: systemImage)
                    .font(.headline)
            } else {
                Text(title)
                    .font(.headline)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .contentCard(cornerRadius: 18)
    }
}

// MARK: - ガラスピルラベル

/// アイコン＋文字の小さいガラスラベル。状態表示などに使う。
struct GlassPillLabel: View {
    let title: String
    var systemImage: String?
    var tint: Color?

    var body: some View {
        Group {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(tint ?? Color.primary)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .glassPill(tint: tint)
    }
}
