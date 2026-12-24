import SwiftUI

// 本家（Flutter版）の色トークンをそのまま持ってきたもの。
// 出典: ui/flutter/lib/shared/theme/app_palette.dart（light / dark）と
// app_theme_color.dart（アクセントカラー）。推測で色を作らないための正本。
// ガラス面そのものは純正 Liquid Glass のまま、色だけ本家に合わせる。

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

/// 本家のアクセントカラー（app_theme_color.dart）。既定は green。
struct TThemeColor {
    let key: String
    let label: String
    let light: Color
    let dark: Color
    let lightForeground: Color
    let darkForeground: Color

    static let all: [TThemeColor] = [
        TThemeColor(key: "green", label: "グリーン",
                    light: Color(hex: 0x79C476), dark: Color(hex: 0xA7F5A2),
                    lightForeground: Color(hex: 0x0E2E12), darkForeground: Color(hex: 0x07310B)),
        TThemeColor(key: "red", label: "レッド",
                    light: Color(hex: 0xE5484D), dark: Color(hex: 0xFF8A8E),
                    lightForeground: .white, darkForeground: Color(hex: 0x3B0507)),
        TThemeColor(key: "rose", label: "ローズ",
                    light: Color(hex: 0xE93D82), dark: Color(hex: 0xFF8AB7),
                    lightForeground: .white, darkForeground: Color(hex: 0x3B071B)),
        TThemeColor(key: "orange", label: "オレンジ",
                    light: Color(hex: 0xF76B15), dark: Color(hex: 0xFFA45B),
                    lightForeground: .white, darkForeground: Color(hex: 0x3A1600)),
        TThemeColor(key: "cyan", label: "シアン",
                    light: Color(hex: 0x0CA678), dark: Color(hex: 0x5EE0B5),
                    lightForeground: .white, darkForeground: Color(hex: 0x003829)),
        TThemeColor(key: "blue", label: "ブルー",
                    light: Color(hex: 0x2563EB), dark: Color(hex: 0x73A7FF),
                    lightForeground: .white, darkForeground: Color(hex: 0x061B3F)),
        TThemeColor(key: "amber", label: "アンバー",
                    light: Color(hex: 0xD99A00), dark: Color(hex: 0xFFD166),
                    lightForeground: Color(hex: 0x211800), darkForeground: Color(hex: 0x302300)),
        TThemeColor(key: "purple", label: "パープル",
                    light: Color(hex: 0x8B5CF6), dark: Color(hex: 0xB794F6),
                    lightForeground: .white, darkForeground: Color(hex: 0x261052)),
    ]

    static func fromKey(_ key: String?) -> TThemeColor {
        all.first { $0.key == key } ?? all[0]
    }
}

/// 本家 AppPalette のうち SwiftUI 側で使う分。
struct TPalette {
    let dark: Bool
    let themeColor: TThemeColor

    init(dark: Bool, themeColorKey: String?) {
        self.dark = dark
        self.themeColor = TThemeColor.fromKey(themeColorKey)
    }

    var bg: Color { dark ? Color(hex: 0x0E1116) : Color(hex: 0xF5F6F8) }
    var railBg: Color { dark ? Color(hex: 0x0A0E14) : Color(hex: 0xE8EBEF) }
    var sideBg: Color { dark ? Color(hex: 0x141922) : Color(hex: 0xEFF1F4) }
    var cardBg: Color { dark ? Color(hex: 0x171D27) : Color(hex: 0xFFFFFF) }
    var cardHoverBg: Color { dark ? Color(hex: 0x1F2733, alpha: 0.60) : Color(hex: 0xF2F4F7, alpha: 0.70) }
    var surfaceSoft: Color { dark ? Color(hex: 0x232C3A) : Color(hex: 0xEBEEF2) }
    var inputBg: Color { dark ? Color(hex: 0x1B222E) : Color(hex: 0xE7EAF0) }
    var border: Color { dark ? Color(hex: 0x2A3342) : Color(hex: 0xD8DCE3) }
    var textPrimary: Color { dark ? Color(hex: 0xF5F5F5) : Color(hex: 0x1A1A1A) }
    var textSecondary: Color { dark ? Color(hex: 0xC4C4CC) : Color(hex: 0x454545) }
    var textMuted: Color { dark ? Color(hex: 0xA8A8B3) : Color(hex: 0x5F5F5F) }

    /// 主操作ボタン（「タスクを作成」）は本家では青でも緑でもなく、
    /// ダークではほぼ白・ライトではほぼ黒（primaryActionBg）。
    var primaryActionBg: Color { dark ? Color(hex: 0xFAFAFA) : Color(hex: 0x1A1A1A) }
    var primaryActionForeground: Color { dark ? Color(hex: 0x18181B) : Color(hex: 0xFFFFFF) }

    var brand: Color { dark ? themeColor.dark : themeColor.light }
    var brandForeground: Color { dark ? themeColor.darkForeground : themeColor.lightForeground }
    var brandSoft: Color { brand.opacity(dark ? 0.10 : 0.08) }
    var error: Color { dark ? Color(hex: 0xFFB4AB) : Color(hex: 0xBA1A1A) }
    var success: Color { dark ? Color(hex: 0x81C784) : Color(hex: 0x276B2B) }

    /// レール／フィルタの選択中背景（シアン #2EC5D3 の薄塗り）。
    var itemActiveBg: Color { Color(hex: 0x2EC5D3, alpha: dark ? 0.34 : 0.24) }
    var progressTrack: Color { dark ? Color(hex: 0x2C3646) : Color(hex: 0xDFE3EA) }
    var taskCardIconBg: Color { dark ? Color(hex: 0x232C3A, alpha: 0.55) : Color(hex: 0xEFF1F4, alpha: 0.65) }
    var taskMeta: Color { dark ? Color(hex: 0xBDBDC6) : Color(hex: 0x4D4D4D) }
    var searchHint: Color { dark ? Color(hex: 0xA3A3AD) : Color(hex: 0x595959) }
}

/// 本家の寸法トークン（app_design_tokens.dart）のうち使う分。
enum TLayout {
    static let railWidth: CGFloat = 78
    static let filterSidebarWidth: CGFloat = 216
    static let contentHeaderHeight: CGFloat = 48
    static let taskRowHeight: CGFloat = 72
    static let controlRadius: CGFloat = 8
    static let glassRadius: CGFloat = 20
    static let glassFloatingInset: CGFloat = 10
}
