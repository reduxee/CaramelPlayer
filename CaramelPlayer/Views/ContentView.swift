import SwiftUI
import AppKit

/// 主题色与通用视觉常量（焦糖主题）
///
/// 跟随系统浅色/深色模式：背景一律使用系统语义色（背景/材质自动切换），
/// 只自定义「焦糖」强调色，并分别为浅/深模式微调明度。
enum Theme {
    /// 焦糖主强调色（浅色模式：偏金棕；深色模式：更亮的琥珀，保证对比度）
    static let caramel = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .vibrantDark]) == .darkAqua
            ? NSColor(calibratedRed: 0.95, green: 0.70, blue: 0.38, alpha: 1)
            : NSColor(calibratedRed: 0.72, green: 0.49, blue: 0.24, alpha: 1)
    })

    /// 播放器页背景取色失败时的兜底背景（深浅模式自适应的中性焦糖色）
    static let defaultBackground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .vibrantDark]) == .darkAqua
            ? NSColor(calibratedRed: 0.16, green: 0.12, blue: 0.08, alpha: 1)
            : NSColor(calibratedRed: 0.96, green: 0.92, blue: 0.85, alpha: 1)
    })

    /// 整窗底色（侧边栏与迷你播放器共用）：浅色 #F5F5F5，深色纯黑
    static let windowBackground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .vibrantDark]) == .darkAqua
            ? NSColor(calibratedWhite: 0.0, alpha: 1)
            : NSColor(calibratedRed: 0xF5 / 255.0, green: 0xF5 / 255.0, blue: 0xF5 / 255.0, alpha: 1)
    })

    /// 右侧内容卡片底色（歌曲列表 / 设置页 / 搜索页）：浅色 #FFFFFF，深色灰色
    static let pageBackground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .vibrantDark]) == .darkAqua
            ? NSColor(calibratedWhite: 0.13, alpha: 1)
            : NSColor(calibratedWhite: 1.0, alpha: 1)
    })

    /// 次级文本（系统语义色，自动适配深浅模式）
    static let secondary = Color.secondary

    /// 顶部条统一高度：侧边栏 Logo 区与右侧内容区工具栏共用
    static let topBarHeight: CGFloat = 74

    /// 隐藏标题栏后，左上角红绿灯按钮占用的高度（侧边栏顶部留白）
    static let trafficLightInset: CGFloat = 22

    /// 通用鼠标悬停高亮：与侧边栏菜单行完全一致的浅色叠加
    /// （浅色模式下是极淡的灰，深色模式下是极淡的白，跟随系统自动适配）
    static let hoverFill = Color.primary.opacity(0.06)

    /// mm:ss 时间格式化（进度条 / 列表时长共用）
    static func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// 主视图：自绘侧边栏 + 内容区 + 底部迷你控制条 + 全窗播放器覆盖层
///
/// 结构：
/// - 列表模式：左侧固定宽度侧边栏（Logo + 焦糖音乐 / 我喜欢的音乐 / 歌曲列表 / 创建的歌单）
///   + 右侧歌曲列表页 + 底部迷你控制条
/// - 播放器模式（activePage == 1）：PlayerDetailView 以覆盖层形式铺满**整个窗口**
///   （盖住侧边栏），左上角提供全屏按钮、右上角提供「收起播放器」按钮
/// - 设置模式：左下角齿轮按钮把右侧内容区切换为 SettingsView
struct ContentView: View {

    @ObservedObject private var player = PlayerManager.shared

    /// 侧边栏当前选中的列表分区
    @State private var section: ListSection = .library
    /// 新建歌单弹窗
    @State private var showCreatePlaylist = false
    @State private var newPlaylistName = ""
    /// 侧边栏悬浮态（行高亮用）
    @State private var sidebarHover: ListSection?
    /// 右侧内容区是否显示设置页（左下角齿轮切换）
    @State private var showSettings = false
    /// 右侧内容区是否显示搜索页（点击工具栏里的搜索框进入）
    @State private var showSearch = false
    /// 齿轮按钮悬浮态
    @State private var settingsHover = false

    var body: some View {
        ZStack {
            // 整窗底色：侧边栏与迷你播放器共用（浅色 #F5F5F5 / 深色纯黑），
            // 右侧内容是一张白色圆角卡片，靠颜色与圆角区分区域，不再使用分隔线
            Theme.windowBackground
                .ignoresSafeArea()

            // ---------- 列表模式主界面 ----------
            VStack(spacing: 0) {
                // 内容区顶到窗口最上沿：忽略隐藏标题栏带来的顶部安全区，
                // 红绿灯按钮只压在左侧边栏上方，右侧列表不受影响
                HStack(spacing: 0) {
                    sidebar
                        .frame(width: 210)
                    detailCard
                }
                .ignoresSafeArea(edges: .top)

                // 迷你控制条常驻（播放器页会整块盖住它）：
                // 若跟随 activePage 插入/移除，列表可用高度会变化，
                // 展开播放器时列表会「跳一下」，同时多出一棵子树的动画开销
                PlayerControlsBar()
            }


            // ---------- 播放器模式：全窗覆盖层 ----------
            if player.activePage == 1 {
                PlayerDetailView(onCollapse: { player.closePlayerDetail() })
                    // 仅从窗口底部滑入 / 向下滑出（位移动画走 transform，最省）
                    .transition(.move(edge: .bottom))
                    .zIndex(10)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: showSettings || showSearch)
        // 释放 SwiftUI 自动塞给搜索框的焦点，否则空格会被当成文字输入
        .releaseAutoTextFocus()
        // 顶部轻量 toast：导入结果 / 跳过损坏文件等状态提示
        .overlay(alignment: .top) { toast }
        .onReceive(NotificationCenter.default.publisher(for: .openImportFolderPanel)) { _ in
            presentImportPanel()
        }
        // 菜单栏「设置…」（⌘,）→ 打开设置页
        .onReceive(NotificationCenter.default.publisher(for: .openSettings)) { _ in
            showSettings = true
        }
        // 行右键菜单 / 播放器页的「新建歌单」→ 弹出新建歌单弹窗
        .onReceive(NotificationCenter.default.publisher(for: .requestCreatePlaylist)) { _ in
            newPlaylistName = ""
            showCreatePlaylist = true
        }
        .alert("新建歌单", isPresented: $showCreatePlaylist) {
            TextField("歌单名称", text: $newPlaylistName)
            Button("创建") {
                _ = player.createPlaylist(named: newPlaylistName)
                newPlaylistName = ""
            }
            Button("取消", role: .cancel) { newPlaylistName = "" }
        } message: {
            Text("输入新歌单的名称")
        }
    }

    // MARK: - 侧边栏（自绘：图标 + 文字，不依赖 NavigationSplitView 的折叠机制）

    private var sidebar: some View {
        VStack(spacing: 0) {
            // 隐藏标题栏后，左上角红绿灯按钮悬浮在此处：只留必要的一点空间
            Color.clear.frame(height: Theme.trafficLightInset)

            // 顶部：App Logo + 「焦糖音乐」（整块高度与右侧工具栏一致，下划线与右侧对齐）
            HStack(spacing: 11) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 38, height: 38)
                Text("焦糖音乐")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: Theme.topBarHeight - Theme.trafficLightInset)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 3) {
                    // 主分区：歌曲 / 专辑 / 艺术家 / 喜欢
                    sidebarRow(title: "歌曲", icon: "music.note.list",
                               target: .library)
                    sidebarRow(title: "专辑", icon: "square.stack",
                               target: .albums)
                    sidebarRow(title: "艺术家", icon: "person.wave.2",
                               target: .artists)
                    sidebarRow(title: "喜欢", icon: "heart.fill",
                               target: .favorites)

                    // 歌单分组头 + 新建按钮
                    HStack {
                        Text("歌单")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.secondary)
                        Spacer()
                        Button {
                            newPlaylistName = ""
                            showCreatePlaylist = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.secondary)
                                .frame(width: 18, height: 18)
                                .hoverHighlight(cornerRadius: 5)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .help("新建歌单")
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 14)
                    .padding(.bottom, 4)

                    ForEach(player.playlists.filter { !$0.isFavorites }) { playlist in
                        sidebarRow(title: playlist.name, icon: "music.note",
                                   target: .playlist(playlist.id))
                            .contextMenu {
                                Button("删除歌单", role: .destructive) {
                                    player.deletePlaylist(playlist.id)
                                    if section == .playlist(playlist.id) { section = .library }
                                }
                            }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, 6)
            }

            Spacer(minLength: 0)

            // 底部：左下角设置（齿轮）按钮
            HStack(spacing: 0) {
                settingsButton
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        // 侧边栏与迷你播放器共用整窗底色（#F5F5F5），不再单独铺色、不再画分隔线
    }

    /// 左下角设置按钮：只有齿轮图标，点击切换右侧为设置页
    private var settingsButton: some View {
        Button {
            showSearch = false
            showSettings.toggle()
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(showSettings ? Theme.caramel : Theme.secondary)
                .frame(width: 30, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(showSettings
                              ? Theme.caramel.opacity(0.15)
                              : (settingsHover ? Theme.hoverFill : Color.clear))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) { settingsHover = hovering }
        }
        .help(showSettings ? "返回歌单（再点一次关闭设置）" : "设置")
    }

    /// 侧边栏行（图标 + 文字 + 选中/悬浮高亮）
    ///
    /// 设置页 / 搜索页打开时取消所有行的选中态，避免「歌曲列表高亮着、右侧却是别的页」的错乱感。
    private func sidebarRow(title: String, icon: String, target: ListSection) -> some View {
        let selected = !showSettings && !showSearch && section == target
        return HStack(spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(selected ? Theme.caramel : Theme.secondary)
                .frame(width: 22)
            Text(title)
                .font(.system(size: 16, weight: selected ? .medium : .regular))
                .foregroundStyle(selected ? .primary : Theme.secondary)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(selected
                      ? Theme.caramel.opacity(0.15)
                      : (sidebarHover == target ? Color.primary.opacity(0.06) : Color.clear))
        )
        .contentShape(Rectangle())
        .onTapGesture {
            section = target
            showSettings = false     // 点击任意列表即退出设置 / 搜索页
            showSearch = false
        }
        .onHover { hovering in
            sidebarHover = hovering ? target : nil
        }
    }

    // MARK: - 右侧内容卡片

    /// 右侧内容容器：底色与整窗一致（和侧边栏 / 迷你播放器连成一体），
    /// 白色圆角内容框由各页面自己绘制（歌曲列表是一张四角圆角的白色框）
    private var detailCard: some View {
        detailPage
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.windowBackground)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(8)
    }

    @ViewBuilder
    private var detailPage: some View {
        if showSettings {
            SettingsView()
                .transition(.opacity)
        } else if showSearch {
            SearchPageView(onBack: { showSearch = false })
                .transition(.opacity)
        } else {
            switch section {
            case .albums:
                AlbumListView()
                    .transition(.opacity)
            case .artists:
                ArtistListView()
                    .transition(.opacity)
            case .library, .favorites, .playlist:
                SongListView(section: section, onSearch: {
                    showSettings = false
                    showSearch = true
                })
                .transition(.opacity)
            }
        }
    }

    // MARK: - Toast 状态提示

    @ViewBuilder
    private var toast: some View {
        if let message = player.statusMessage {
            Text(message)
                .font(.callout)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.caramel.opacity(0.35)))
                .shadow(radius: 8, y: 2)
                .padding(.top, 34)
                .transition(.move(edge: .top).combined(with: .opacity))
                // 同一条消息重复出现也要重新计时
                .task(id: message) {
                    try? await Task.sleep(nanoseconds: 3_200_000_000)
                    if player.statusMessage == message {
                        withAnimation(.easeOut(duration: 0.25)) {
                            player.statusMessage = nil
                        }
                    }
                }
        }
    }

    // MARK: - 导入文件夹（NSOpenPanel）

    private func presentImportPanel() {
        let panel = NSOpenPanel()
        panel.title = "选择音乐文件夹"
        panel.message = "将递归扫描文件夹（含子文件夹）内的音频文件"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.audio, .folder]

        guard panel.runModal() == .OK, let url = panel.url else { return }
        player.addLibraryFolder(url)
    }
}

// MARK: - 通用悬停高亮

/// 鼠标悬停时在控件背后垫一层半透明白色（全应用按钮共用，保证交互反馈一致）
///
/// 说明：白色叠在纯白页面上几乎不可见，因此额外描一条极淡的边，
/// 让浅色背景上也能看出「这里可点」；深色 / 取色背景上则以白色底为主。
private struct HoverHighlightModifier: ViewModifier {

    var cornerRadius: CGFloat
    var enabled: Bool

    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(hovering && enabled ? Theme.hoverFill : Color.clear)
            )
            .animation(.easeOut(duration: 0.12), value: hovering)
            .onHover { hovering = $0 }
    }
}

extension View {
    /// 悬停高亮（半透明白色底）
    func hoverHighlight(cornerRadius: CGFloat = 7, enabled: Bool = true) -> some View {
        modifier(HoverHighlightModifier(cornerRadius: cornerRadius, enabled: enabled))
    }
}

// MARK: - 悬浮滚动条

/// 探测视图：只用来找 NSScrollView，**不接收任何鼠标事件**
///
/// 它是内容的 background，会铺满整个内容区；如果让它参与命中测试，
/// 滚动条所在的那条空白区域（专辑 / 艺术家网格右侧的内边距）会被它吃掉，
/// 滚动条就抓不住了。
private final class PassthroughProbeView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// 让所在的 NSScrollView 使用悬浮滚动条：滚动时出现、静止后自动淡出、不占布局宽度
///
/// SwiftUI 的 ScrollView 底层就是 NSScrollView，而系统默认在接鼠标时会显示常驻的宽灰条。
/// 这里用一个探测视图向上找到 NSScrollView，把它的 `scrollerStyle` 设为 `.overlay`。
/// 用法：挂在 ScrollView **内部**内容的 background 上（这样才能沿父视图链找到滚动视图）。
struct OverlayScrollerStyle: NSViewRepresentable {

    func makeNSView(context: Context) -> NSView {
        let view = PassthroughProbeView(frame: .zero)
        DispatchQueue.main.async { apply(from: view) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { apply(from: nsView) }
    }

    private func apply(from view: NSView) {
        var current: NSView? = view
        while let candidate = current {
            if let scrollView = candidate as? NSScrollView {
                // 只在样式不同的时候才设置：重复赋值会让 AppKit 重建滚动条，
                // 正在进行的拖拽会被打断
                if scrollView.scrollerStyle != .overlay {
                    scrollView.scrollerStyle = .overlay
                }
                return
            }
            current = candidate.superview
        }
    }
}

extension View {
    /// 悬浮滚动条样式（需挂在 ScrollView 内部内容的 background 上）
    func overlayScrollerStyle() -> some View {
        background(OverlayScrollerStyle())
    }
}

// MARK: - 字母索引条

/// 一个字母分组：字母 + 该字母第一项的 id（歌曲列表 / 专辑列表 / 艺术家列表共用）
struct LetterGroup<ID: Hashable>: Identifiable {
    let letter: String
    let target: ID
    var id: String { letter }
}

/// 右侧字母索引条：点击跳到该字母的第一项
struct LetterIndexBar<ID: Hashable>: View {

    let groups: [LetterGroup<ID>]
    let proxy: ScrollViewProxy

    var body: some View {
        VStack(spacing: 1) {
            ForEach(groups) { group in
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        proxy.scrollTo(group.target, anchor: .top)
                    }
                } label: {
                    Text(group.letter)
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 15, height: 13)
                        .hoverHighlight(cornerRadius: 4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("跳到 \(group.letter) 开头的第一项")
            }
        }
        .padding(.trailing, 3)
        .padding(.vertical, 8)
    }
}

// MARK: - 焦点修正

extension View {
    /// 页面出现后主动退出「自动聚焦到文本框」的状态
    ///
    /// macOS 的 SwiftUI 会在窗口 / 页面出现时把其中的 TextField（本项目的搜索框）
    /// 自动设为第一响应者 —— 这会让「空格 = 播放/暂停」变成往搜索框里打空格。
    /// 页面出现后延迟一小段时间（等系统完成自动聚焦）再把焦点交还给窗口本身，
    /// 用户之后点击搜索框仍可正常输入。
    func releaseAutoTextFocus() -> some View {
        onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                guard let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible })
                else { return }
                if window.firstResponder is NSTextView {
                    window.makeFirstResponder(nil)
                }
            }
        }
    }
}
