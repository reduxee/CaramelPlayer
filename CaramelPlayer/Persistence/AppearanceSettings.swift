import AppKit
import SwiftUI

/// 外观设置：浅色 / 深色 / 跟随系统
///
/// 选择后立即作用于整个 App（所有窗口），并写入 UserDefaults，下次启动继续生效。
@MainActor
final class AppearanceSettings: ObservableObject {

    static let shared = AppearanceSettings()

    /// 可选的外观模式
    enum Mode: String, CaseIterable, Identifiable {
        case auto   // 跟随系统
        case light  // 浅色
        case dark   // 深色

        var id: String { rawValue }

        var label: String {
            switch self {
            case .auto:  return "自动"
            case .light: return "浅色"
            case .dark:  return "深色"
            }
        }

        var iconName: String {
            switch self {
            case .auto:  return "circle.lefthalf.filled"
            case .light: return "sun.max"
            case .dark:  return "moon"
            }
        }
    }

    private static let key = "caramel.appearance"

    /// 当前外观模式（修改后立即应用并持久化）
    @Published var mode: Mode {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: Self.key)
            apply()
        }
    }

    private init() {
        let raw = UserDefaults.standard.string(forKey: Self.key) ?? Mode.auto.rawValue
        mode = Mode(rawValue: raw) ?? .auto
        apply()
    }

    /// 把当前模式应用到整个 App：nil = 跟随系统
    ///
    /// 注意：不能用 `NSApp`（它是隐式解包的可选值，在 App 的 init 阶段还是 nil，会直接崩溃），
    /// 这里统一用 `NSApplication.shared`。
    func apply() {
        let app = NSApplication.shared
        switch mode {
        case .auto:  app.appearance = nil
        case .light: app.appearance = NSAppearance(named: .aqua)
        case .dark:  app.appearance = NSAppearance(named: .darkAqua)
        }
    }
}
