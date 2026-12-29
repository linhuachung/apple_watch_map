import SwiftUI

enum ThemeMode: String, CaseIterable, Identifiable {
    case auto, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: return tr("Tự động", "Auto")
        case .light: return tr("Sáng", "Light")
        case .dark: return tr("Tối", "Dark")
        }
    }
    var symbol: String {
        switch self {
        case .auto: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }
}

/// Bảng màu cho từng giao diện. Biển báo giao thông giữ màu quy định, không đổi theo giao diện.
struct Palette {
    let scheme: ColorScheme
    let background: Color
    let card: Color
    let text: Color
    let secondaryText: Color
    let route: Color
    let go: Color
    let warn: Color
    let warnText: Color
    let danger: Color
    let muted: Color
    let pill: Color
    let pillText: Color

    static let dark = Palette(
        scheme: .dark,
        background: .black,
        card: Color(white: 0.16),
        text: .white,
        secondaryText: Color(white: 0.7),
        route: Color(red: 0.25, green: 0.55, blue: 1.0),
        go: Color(red: 0.04, green: 0.46, blue: 0.20),
        warn: Color(red: 1.0, green: 0.62, blue: 0.10),
        warnText: .black,
        danger: Color(red: 0.78, green: 0.09, blue: 0.09),
        muted: Color(white: 0.30),
        pill: Color.black.opacity(0.70),
        pillText: .white
    )

    static let light = Palette(
        scheme: .light,
        background: Color(white: 0.96),
        card: .white,
        text: .black,
        secondaryText: Color(white: 0.35),
        route: Color(red: 0.05, green: 0.38, blue: 0.90),
        go: Color(red: 0.04, green: 0.44, blue: 0.19),
        warn: Color(red: 1.0, green: 0.72, blue: 0.20),
        warnText: .black,
        danger: Color(red: 0.74, green: 0.07, blue: 0.07),
        muted: Color(red: 0.35, green: 0.37, blue: 0.40),
        pill: Color.white.opacity(0.92),
        pillText: .black
    )
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette.dark
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

enum ThemeResolver {
    /// Chế độ tự động: sáng từ 07:00 đến 16:59, tối còn lại (theo giờ của đồng hồ). Tháng đông trời còn tối lúc 06:00.
    static func scheme(for mode: ThemeMode, at date: Date) -> ColorScheme {
        switch mode {
        case .light: return .light
        case .dark: return .dark
        case .auto:
            let h = Calendar.current.component(.hour, from: date)
            return (h >= 7 && h < 17) ? .light : .dark
        }
    }
}

/// Bọc toàn bộ app: tính giao diện hiện tại (mỗi phút kiểm tra lại cho chế độ tự động)
/// rồi truyền bảng màu và colorScheme xuống, bản đồ cũng theo đó.
struct ThemedRoot<Content: View>: View {
    @EnvironmentObject var settings: AppSettings
    @ViewBuilder var content: () -> Content

    var body: some View {
        TimelineView(.everyMinute) { ctx in
            let scheme = ThemeResolver.scheme(for: settings.themeMode, at: ctx.date)
            let p = scheme == .dark ? Palette.dark : Palette.light
            content()
                // Đổi ngôn ngữ thì dựng lại toàn bộ màn hình để chữ cập nhật ngay.
                .id(settings.lang)
                .environment(\.palette, p)
                .environment(\.colorScheme, scheme)
#if os(iOS)
                // Thanh trạng thái và các màn hệ thống trên iPhone cũng theo giao diện đã chọn.
                .preferredColorScheme(scheme)
#endif
        }
    }
}
