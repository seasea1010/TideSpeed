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
// - ガラスの下には AmbientBackground のような色のある背景を置く。
//   真っ白／真っ黒の上だとガラスが板に見えてしまうため。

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
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 16, interactive: Bool = false, tint: Color? = nil) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(
                tidespeedGlass(tint: tint, interactive: interactive),
                in: .rect(cornerRadius: cornerRadius)
            )
        } else {
            background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                }
                .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 2)
        }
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
                    Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                }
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
                    Circle().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                }
        }
    }

    /// 全面のガラス背景。サイドバー、シート、設定画面の地に使う。
    /// 中身の浮遊要素（カードやボタン）はこの上に別途ガラスで載せる。
    @ViewBuilder
    func glassBackdrop() -> some View {
        if #available(macOS 26.0, *) {
            background {
                Color.clear.glassEffect(.regular, in: Rectangle())
            }
        } else {
            background(.ultraThinMaterial)
        }
    }

    /// ボタンをガラスにする。prominent は主操作（作成、再開など）用。
    @ViewBuilder
    func glassButton(prominent: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            if prominent {
                buttonStyle(.glassProminent)
            } else {
                buttonStyle(.glass)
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
        padding(.horizontal, 10)
            .padding(.vertical, 7)
            .glassCard(cornerRadius: cornerRadius, interactive: true)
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
            // 本家と同じ配置・濃さ: 左上シアン、左下ブランド緑、
            // 右上濃紺、下中央ティール。境界が見えない薄さに留める。
            pool(color: Color(hex: 0x2EC5D3), alpha: dark ? 0.20 : 0.13,
                 x: -1.15, y: -0.85)
            pool(color: palette.brand, alpha: dark ? 0.13 : 0.10,
                 x: -1.25, y: 0.95)
            pool(color: Color(hex: 0x1D4E89), alpha: dark ? 0.22 : 0.10,
                 x: 1.2, y: -1.0)
            pool(color: Color(hex: 0x146B7D), alpha: dark ? 0.12 : 0.07,
                 x: 0.35, y: 1.25)
        }
        .clipped()
        .ignoresSafeArea()
    }

    private func pool(color: Color, alpha: Double, x: Double, y: Double) -> some View {
        RadialGradient(
            colors: [color.opacity(alpha), color.opacity(0)],
            center: UnitPoint(x: (x + 1) / 2, y: (y + 1) / 2),
            startRadius: 0,
            endRadius: 620
        )
    }
}

/// 本家の主操作ボタン（AppPrimaryButton）。青い prominent ではなく、
/// ダークではほぼ白地に黒文字、ライトではほぼ黒地に白文字、角丸8。
struct PrimaryActionButtonStyle: ButtonStyle {
    let palette: TPalette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(palette.primaryActionForeground)
            .padding(.horizontal, 16)
            .frame(height: 40)
            .background(
                palette.primaryActionBg.opacity(configuration.isPressed ? 0.82 : 1),
                in: RoundedRectangle(cornerRadius: TLayout.controlRadius, style: .continuous)
            )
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
        .glassCard(cornerRadius: 18)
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
        .glassPill(tint: tint?.opacity(0.35))
    }
}
