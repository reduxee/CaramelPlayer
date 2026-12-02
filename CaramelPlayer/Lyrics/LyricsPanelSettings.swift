import Foundation
import SwiftUI

/// 歌词面板（主窗口播放页右侧）的显示设置
///
/// 目前只有字号：常规行使用 `fontSize`，当前演唱行在此基础上 +2pt 并加粗。
/// 设置项持久化到 UserDefaults，重启后保持。
@MainActor
final class LyricsPanelSettings: ObservableObject {

    static let shared = LyricsPanelSettings()

    private enum Keys {
        static let fontSize = "caramel.lyricsPanel.fontSize"
    }

    /// 歌词常规行字号（16...34，默认 19）
    @Published var fontSize: Double {
        didSet { UserDefaults.standard.set(fontSize, forKey: Keys.fontSize) }
    }

    /// 当前演唱行字号：比常规行大 2pt，保持原有的「略大 + 加粗」突出效果
    var activeFontSize: CGFloat { CGFloat(fontSize) + 2 }

    private init() {
        fontSize = UserDefaults.standard.object(forKey: Keys.fontSize) as? Double ?? 19
    }
}
