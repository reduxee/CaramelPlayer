import SwiftUI
import AppKit

/// 桌面歌词控制器：管理悬浮歌词面板（NSPanel）的显隐、锁定与外观，并用 UserDefaults 记忆设置
///
/// 面板特性：
/// - 无边框 + 透明背景（nonactivatingPanel：不抢主窗口焦点）；
/// - 悬浮在所有空间之上（canJoinAllSpaces）；
/// - 未锁定时可直接拖动（isMovableByWindowBackground），位置由 setFrameAutosaveName 自动记忆；
/// - 鼠标悬浮出现控制条：关闭 / 锁定；锁定后不可拖动，悬浮只显示「解锁」。
@MainActor
final class DesktopLyricsController: ObservableObject {

    static let shared = DesktopLyricsController()

    private enum Keys {
        static let visible = "caramel.desktopLyrics.visible"
        static let locked  = "caramel.desktopLyrics.locked"
        static let fontSize = "caramel.desktopLyrics.fontSize"
        static let colorIndex = "caramel.desktopLyrics.colorIndex"
    }

    // MARK: - 可调设置（全部持久化）

    /// 是否显示桌面歌词（底栏「词」按钮 / 设置页开关共同驱动）
    @Published var isVisible: Bool {
        didSet { UserDefaults.standard.set(isVisible, forKey: Keys.visible); syncPanel() }
    }
    /// 锁定：不可拖动，悬浮只显示解锁
    @Published var isLocked: Bool {
        didSet { UserDefaults.standard.set(isLocked, forKey: Keys.locked); applyLockState() }
    }
    /// 歌词字号（18...48）
    @Published var fontSize: Double {
        didSet {
            UserDefaults.standard.set(fontSize, forKey: Keys.fontSize)
            resizePanel()
        }
    }
    /// 文字颜色（索引对应 palette）
    @Published var colorIndex: Int {
        didSet { UserDefaults.standard.set(colorIndex, forKey: Keys.colorIndex) }
    }

    /// 可选文字颜色
    static let palette: [Color] = [.white, Theme.caramel, .yellow, .cyan, .pink, .green]
    static let paletteNames = ["白色", "焦糖", "黄色", "青色", "粉色", "绿色"]

    var textColor: Color {
        DesktopLyricsController.palette.indices.contains(colorIndex) ? DesktopLyricsController.palette[colorIndex] : .white
    }

    // MARK: - 面板

    private var panel: NSPanel?

    /// 面板高度：按字号预留最多两行歌词（双语歌词中文 + 读音），避免大字时被裁切
    private var panelHeight: CGFloat { max(120, CGFloat(fontSize) * 2.9 + 40) }

    /// 面板默认停靠位置：主屏底部居中
    private var defaultFrame: NSRect {
        let size = NSSize(width: 800, height: panelHeight)
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSRect(x: screen.midX - size.width / 2,
                      y: screen.minY + 120,
                      width: size.width,
                      height: size.height)
    }

    private init() {
        let d = UserDefaults.standard
        isVisible = d.object(forKey: Keys.visible) as? Bool ?? false
        isLocked = d.bool(forKey: Keys.locked)
        fontSize = d.object(forKey: Keys.fontSize) as? Double ?? 30
        colorIndex = d.object(forKey: Keys.colorIndex) as? Int ?? 0
    }

    /// 底栏「词」按钮：一键开关
    func toggle() { isVisible.toggle() }

    /// 恢复面板到默认停靠位置（设置页按钮）
    func resetPosition() {
        guard let panel else { return }
        panel.setFrameOrigin(defaultFrame.origin)
    }

    /// App 启动时恢复上次的桌面歌词显示状态
    func restoreOnLaunch() {
        if isVisible { syncPanel() }
    }

    private func syncPanel() {
        if isVisible {
            ensurePanel()
            resizePanel()
            applyLockState()
            panel?.orderFrontRegardless()
            clampPanelToScreen()
        } else {
            panel?.orderOut(nil)
        }
    }

    private func ensurePanel() {
        guard panel == nil else { return }
        let p = NSPanel(contentRect: defaultFrame,
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered,
                        defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.isReleasedWhenClosed = false
        p.becomesKeyOnlyIfNeeded = true
        p.contentView = NSHostingView(rootView: DesktopLyricsView())
        // 位置自动记忆：拖动后写入 UserDefaults，下次启动恢复
        p.setFrameAutosaveName("DesktopLyricsPanel")
        // 拖动结束后把面板收回屏幕范围内，不允许超出桌面边缘
        NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification,
                                               object: p, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.clampPanelToScreen() }
        }
        panel = p
    }

    /// 把面板位置限制在所在屏幕的可见区域内（贴边但不越界）
    private func clampPanelToScreen() {
        guard let panel, panel.isVisible else { return }
        let screen = panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame
        guard let screen else { return }
        let frame = panel.frame
        let x = min(max(frame.minX, screen.minX), screen.maxX - frame.width)
        let y = min(max(frame.minY, screen.minY), screen.maxY - frame.height)
        let clamped = NSPoint(x: x, y: y)
        if panel.frame.origin != clamped {
            panel.setFrameOrigin(clamped)
        }
    }

    private func applyLockState() {
        panel?.isMovableByWindowBackground = !isLocked
    }

    /// 字号变化后调整面板高度（宽度与位置保持不变）
    private func resizePanel() {
        guard let panel else { return }
        let newHeight = panelHeight
        guard abs(panel.frame.height - newHeight) > 0.5 else { return }
        var frame = panel.frame
        frame.size.height = newHeight
        panel.setFrame(frame, display: true)
        clampPanelToScreen()
    }
}

/// 桌面歌词面板内容：当前演唱行 + 悬浮控制条（关闭 / 锁定 / 解锁）
private struct DesktopLyricsView: View {

    @ObservedObject private var player = PlayerManager.shared
    @ObservedObject private var controller = DesktopLyricsController.shared
    @State private var isHovering = false

    /// 当前演唱行文本；无同步歌词 / 暂无高亮时退化为歌名
    private var currentLine: String? {
        guard player.currentLyrics.isSynced,
              let i = player.activeLyricIndex,
              player.currentLyrics.lines.indices.contains(i) else { return nil }
        let t = player.currentLyrics.lines[i].text
        return t.isEmpty ? nil : t
    }

    var body: some View {
        ZStack {
            // 解锁状态下鼠标悬浮：铺满整个面板的黑色半透明底
            // 尺寸固定为窗口大小（只随字号变化），不随歌词文字长短伸缩
            RoundedRectangle(cornerRadius: 14)
                .fill(isHovering && !controller.isLocked ? Color.black.opacity(0.45) : Color.clear)

            Group {
                if let line = currentLine {
                    Text(line)
                } else {
                    Text(player.currentSong?.title ?? "焦糖音乐")
                        .opacity(0.75)
                }
            }
            .font(.system(size: controller.fontSize, weight: .semibold))
            .foregroundStyle(controller.textColor)
            // 双层阴影：在任意桌面壁纸上都保持可读（透明背景的补偿）
            .shadow(color: .black.opacity(0.55), radius: 2.5, x: 0, y: 1)
            .shadow(color: .black.opacity(0.4), radius: 0.6, x: 0, y: 0)
            // 双语歌词（中文 + 读音）合并后是两行文本：上下居中展示，两行一起高亮
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.4)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if isHovering {
                controlBar
                    .transition(.opacity)
            }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) { isHovering = hovering }
        }
    }

    // MARK: - 悬浮控制条（锁定后只剩解锁）

    private var controlBar: some View {
        HStack(spacing: 6) {
            if controller.isLocked {
                pillButton(icon: "lock.open.fill", tip: "解锁") { controller.isLocked = false }
            } else {
                pillButton(icon: "lock.fill", tip: "锁定（锁定后不可拖动）") { controller.isLocked = true }
                pillButton(icon: "xmark", tip: "关闭桌面歌词") { controller.isVisible = false }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(.black.opacity(0.45)))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .padding(8)
    }

    private func pillButton(icon: String, tip: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(tip)
    }
}
