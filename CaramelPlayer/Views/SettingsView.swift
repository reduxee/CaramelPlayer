import SwiftUI
import AppKit

/// 设置页左侧的设置项
enum SettingsTab: String, CaseIterable, Identifiable {
    case appearance
    case shortcuts
    case lyrics
    case musicLibrary

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appearance:   return "外观"
        case .shortcuts:    return "快捷键"
        case .lyrics:       return "歌词"
        case .musicLibrary: return "音乐库"
        }
    }

    var icon: String {
        switch self {
        case .appearance:   return "paintbrush"
        case .shortcuts:    return "keyboard"
        case .lyrics:       return "text.quote"
        case .musicLibrary: return "folder"
        }
    }

    var subtitle: String {
        switch self {
        case .appearance:   return "切换浅色 / 深色外观，或跟随系统"
        case .shortcuts:    return "自定义播放控制快捷键，仅在本应用窗口前台时生效"
        case .lyrics:       return "调整歌词面板与桌面歌词的字号、颜色等显示效果"
        case .musicLibrary: return "自定义文件夹"
        }
    }
}

/// 页面：设置
///
/// 由左侧边栏左下角的齿轮按钮进入，内容区整块切换为本页；
/// 本页自身再分两栏：左边是设置项列表（快捷键 / 歌词 / 音乐库），右边是对应面板。
struct SettingsView: View {

    @ObservedObject private var store = ShortcutStore.shared
    @ObservedObject private var player = PlayerManager.shared
    @ObservedObject private var desktop = DesktopLyricsController.shared
    @ObservedObject private var lyricsPanel = LyricsPanelSettings.shared
    @ObservedObject private var appearance = AppearanceSettings.shared

    @State private var tab: SettingsTab = .appearance
    @State private var hoveredTab: SettingsTab?
    /// 清空音乐库的二次确认弹窗
    @State private var showClearLibraryConfirm = false

    var body: some View {
        HStack(spacing: 0) {
            tabList
                .frame(width: 168)
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Theme.pageBackground)
        // 离开设置页时若仍在录制，视为放弃
        .onDisappear { store.cancelRecording() }
        // 清空音乐库：破坏性操作，必须二次确认
        .alert("清空音乐库", isPresented: $showClearLibraryConfirm) {
            Button("清空", role: .destructive) { player.clearLibrary() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将清空全部 \(player.songs.count) 首歌曲、播放列表与自建歌单，并停止当前播放。自定义文件夹会保留，可点「更新音乐」重新扫描回来。相当于初始化，无法撤销。")
        }
    }

    // MARK: - 左：设置项列表

    private var tabList: some View {
        VStack(spacing: 0) {
            HStack {
                Text("设置")
                    .font(.system(size: 20, weight: .semibold))
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: Theme.topBarHeight)
            // 顶部区域与整窗底色一致（#F5F5F5），和侧边栏连成一体
            .background(Theme.windowBackground)


            VStack(alignment: .leading, spacing: 3) {
                ForEach(SettingsTab.allCases) { item in
                    tabRow(item)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 8)

            Spacer(minLength: 0)
        }
        .background(Theme.pageBackground)
    }

    private func tabRow(_ item: SettingsTab) -> some View {
        let selected = tab == item
        return HStack(spacing: 10) {
            Image(systemName: item.icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(selected ? Theme.caramel : Theme.secondary)
                .frame(width: 20)
            Text(item.title)
                .font(.system(size: 14, weight: selected ? .medium : .regular))
                .foregroundStyle(selected ? .primary : Theme.secondary)
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(selected
                      ? Theme.caramel.opacity(0.15)
                      : (hoveredTab == item ? Theme.hoverFill : Color.clear))
        )
        .contentShape(Rectangle())
        .onTapGesture { tab = item }
        .onHover { hovering in
            hoveredTab = hovering ? item : nil
        }
    }

    // MARK: - 右：对应面板

    @ViewBuilder
    private var detail: some View {
        switch tab {
        case .appearance:   appearancePane
        case .shortcuts:    shortcutsPane
        case .lyrics:       lyricsPane
        case .musicLibrary: musicLibraryPane
        }
    }

    private func paneHeader(_ subtitle: String) -> some View {
        HStack(spacing: 10) {
            Text(tab.title)
                .font(.system(size: 20, weight: .semibold))
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 20)
        .frame(height: Theme.topBarHeight)
        // 顶部区域与整窗底色一致（#F5F5F5），和左侧标题行连成一条
        .background(Theme.windowBackground)
    }

    // MARK: - 面板：外观（浅色 / 深色 / 自动）

    private var appearancePane: some View {
        VStack(spacing: 0) {
            paneHeader(SettingsTab.appearance.subtitle)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    sectionTitle("外观模式")

                    HStack(spacing: 20) {
                        ForEach(AppearanceSettings.Mode.allCases) { mode in
                            appearanceCard(mode)
                        }
                    }

                    Text("「自动」跟随系统的浅色 / 深色外观；选择「浅色」或「深色」后，本 App 始终使用该外观。设置会被记住，下次启动继续生效。")
                        .font(.caption)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// 一张外观卡片：预览缩略图 + 下方文字；选中项外面套一圈强调色圆角描边
    private func appearanceCard(_ mode: AppearanceSettings.Mode) -> some View {
        let selected = appearance.mode == mode
        return VStack(spacing: 9) {
            AppearanceThumbnail(mode: mode)
                .padding(4)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(selected ? Theme.caramel : Color.clear, lineWidth: 2.5)
                )
            Text(mode.label)
                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? .primary : Theme.secondary)
        }
        .contentShape(Rectangle())
        .onTapGesture { appearance.mode = mode }
    }

    // MARK: - 面板一：快捷键

    private var shortcutsPane: some View {
        VStack(spacing: 0) {
            paneHeader(SettingsTab.shortcuts.subtitle)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    sectionTitle("播放控制")

                    VStack(spacing: 0) {
                        ForEach(ShortcutAction.allCases, id: \.id) { action in
                            shortcutRow(for: action)
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.primary.opacity(0.035))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(Color.primary.opacity(0.08))
                    )

                    Text("快捷键仅在「焦糖音乐」窗口处于前台时生效，不会注册系统全局热键。点击右侧按键框后按下新的组合键即可修改（支持 ⌘ / ⌥ / ⌃ / ⇧ 组合），按 Esc 取消。")
                        .font(.caption)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack {
                        Button {
                            store.resetAll()
                        } label: {
                            Label("恢复全部默认", systemImage: "arrow.counterclockwise")
                                .font(.system(size: 12))
                        }
                        .controlSize(.small)
                        .help("把所有快捷键恢复为出厂设置")
                        Spacer()
                    }
                    .padding(.top, 2)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - 面板二：歌词（歌词面板 + 桌面歌词）

    private var lyricsPane: some View {
        VStack(spacing: 0) {
            paneHeader(SettingsTab.lyrics.subtitle)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    sectionTitle("歌词面板")
                    lyricsPanelCard

                    sectionTitle("桌面歌词")
                        .padding(.top, 8)
                    desktopLyricsCard

                    Text("桌面歌词悬浮在所有窗口之上，直接拖动即可移动位置。鼠标移上去会出现「关闭」与「锁定」按钮；锁定后不可拖动，悬浮时只显示「解锁」。")
                        .font(.caption)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// 小标题：用于把面板分成「歌词面板 / 桌面歌词」两块
    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Theme.secondary)
            .padding(.horizontal, 4)
    }

    // MARK: - 歌词面板设置卡片（主窗口播放页右侧的歌词）

    private var lyricsPanelCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                desktopRowIcon("textformat.size")
                Text("字号")
                    .font(.system(size: 13))
                Spacer(minLength: 12)
                Slider(value: $lyricsPanel.fontSize, in: 16...34)
                    .frame(width: 180)
                    .tint(Theme.caramel)
                Text("\(Int(lyricsPanel.fontSize)) pt")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 48, alignment: .trailing)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)


            // 效果预览：普通行 + 当前演唱行
            VStack(spacing: 10) {
                Text("普通歌词的显示效果")
                    .font(.system(size: CGFloat(lyricsPanel.fontSize)))
                    .foregroundStyle(Color.primary.opacity(0.35))
                Text("当前演唱行的高亮效果")
                    .font(.system(size: lyricsPanel.activeFontSize, weight: .bold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.primary.opacity(0.10))
                    )
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.08))
        )
    }

    /// 桌面歌词设置卡片（拆成单行子视图，避免超长表达式）
    private var desktopLyricsCard: some View {
        VStack(spacing: 0) {
            desktopSwitchRow
            desktopFontSizeRow
            desktopColorRow
            desktopPreviewRow
            desktopLockRow
            desktopPositionRow
        }
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.08))
        )
    }

    private func desktopRowIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.caramel)
            .frame(width: 18)
    }

    private var desktopSwitchRow: some View {
        HStack(spacing: 12) {
            desktopRowIcon("eye")
            VStack(alignment: .leading, spacing: 2) {
                Text("显示桌面歌词")
                    .font(.system(size: 13))
                Text("也可以点底部播放条右侧的「词」按钮快速开关")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 12)
            Toggle("", isOn: $desktop.isVisible)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var desktopFontSizeRow: some View {
        HStack(spacing: 12) {
            desktopRowIcon("textformat.size")
            Text("字号")
                .font(.system(size: 13))
            Spacer(minLength: 12)
            Slider(value: $desktop.fontSize, in: 18...48)
                .frame(width: 180)
                .tint(Theme.caramel)
            Text("\(Int(desktop.fontSize)) pt")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.secondary)
                .frame(width: 48, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var desktopColorRow: some View {
        HStack(spacing: 12) {
            desktopRowIcon("paintpalette")
            Text("文字颜色")
                .font(.system(size: 13))
            Spacer(minLength: 12)
            HStack(spacing: 6) {
                ForEach(Array(DesktopLyricsController.palette.enumerated()), id: \.offset) { index, color in
                    Button {
                        desktop.colorIndex = index
                    } label: {
                        Circle()
                            .fill(color)
                            .frame(width: 18, height: 18)
                            .overlay(
                                Circle().strokeBorder(
                                    desktop.colorIndex == index ? Theme.caramel : Color.primary.opacity(0.15),
                                    lineWidth: desktop.colorIndex == index ? 2 : 1
                                )
                            )
                            .padding(2)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help(DesktopLyricsController.paletteNames[index])
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var desktopPreviewRow: some View {
        Text("这一句歌词的显示效果")
            .font(.system(size: CGFloat(desktop.fontSize), weight: .semibold))
            .foregroundStyle(desktop.textColor)
            .shadow(color: .black.opacity(0.55), radius: 2.5, x: 0, y: 1)
            .shadow(color: .black.opacity(0.4), radius: 0.6, x: 0, y: 0)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.black.opacity(0.85))
    }

    private var desktopLockRow: some View {
        HStack(spacing: 12) {
            desktopRowIcon(desktop.isLocked ? "lock.fill" : "lock.open")
            VStack(alignment: .leading, spacing: 2) {
                Text(desktop.isLocked ? "已锁定（悬浮窗不可拖动）" : "未锁定（悬浮窗可拖动）")
                    .font(.system(size: 13))
                Text("鼠标移到悬浮歌词上即可看到关闭 / 锁定按钮")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 12)
            Button(desktop.isLocked ? "解锁" : "锁定") {
                desktop.isLocked.toggle()
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var desktopPositionRow: some View {
        HStack(spacing: 12) {
            desktopRowIcon("arrow.up.left.and.arrow.down.right")
            Text("位置")
                .font(.system(size: 13))
            Spacer(minLength: 12)
            Button("恢复默认位置") {
                desktop.resetPosition()
            }
            .controlSize(.small)
            .disabled(!desktop.isVisible)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - 面板三：音乐库（自定义文件夹）

    private var musicLibraryPane: some View {
        VStack(spacing: 0) {
            paneHeader(SettingsTab.musicLibrary.subtitle)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    sectionTitle("自定义文件夹")
                    foldersCard

                    Text("可添加多个不同位置的文件夹。添加 / 移除文件夹都只登记配置，不会改动歌曲列表；只有「更新音乐」会同步列表——补入文件夹里新增的音频，移除已删除或已不在任何文件夹内的歌曲。歌曲按拼音排序展示。")
                        .font(.caption)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// 文件夹列表 + 添加 / 清空（拆成单行子视图，避免超长表达式）
    private var foldersCard: some View {
        VStack(spacing: 0) {
            if player.libraryFolders.isEmpty {
                HStack(spacing: 12) {
                    desktopRowIcon("folder")
                    Text("还没有添加文件夹")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            } else {
                ForEach(player.libraryFolders, id: \.path) { folder in
                    folderRow(folder)
                }
            }


            addFolderRow


            updateMusicRow


            clearLibraryRow
        }
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.08))
        )
    }

    private func folderRow(_ folder: URL) -> some View {
        HStack(spacing: 12) {
            desktopRowIcon("folder")
            VStack(alignment: .leading, spacing: 2) {
                Text(folder.lastPathComponent)
                    .font(.system(size: 13))
                    .lineLimit(1)
                Text(folder.path)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            Spacer(minLength: 12)
            Button("移除") {
                player.removeLibraryFolder(folder)
            }
            .controlSize(.small)
            .tint(.red)
            .help("只取消登记这个文件夹；其中的歌曲在点「更新音乐」后才会从列表移除")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var addFolderRow: some View {
        HStack(spacing: 12) {
            desktopRowIcon("folder.badge.plus")
            VStack(alignment: .leading, spacing: 2) {
                Text("添加文件夹…")
                    .font(.system(size: 13))
                Text("只登记文件夹，不改动歌曲列表；添加后点「更新音乐」同步")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 12)
            Button("添加") {
                presentImportPanel()
            }
            .controlSize(.small)
            .tint(Theme.caramel)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var updateMusicRow: some View {
        HStack(spacing: 12) {
            desktopRowIcon("arrow.triangle.2.circlepath")
            VStack(alignment: .leading, spacing: 2) {
                Text("更新音乐")
                    .font(.system(size: 13))
                Text("唯一改动歌曲列表的入口：补入新增歌曲，移除已删除或不在文件夹内的歌曲")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 12)
            if player.isLoadingLibrary {
                ProgressView()
                    .controlSize(.small)
            }
            Button("更新") {
                player.updateLibrary()
            }
            .controlSize(.small)
            .tint(Theme.caramel)
            .disabled(player.isLoadingLibrary || (player.songs.isEmpty && player.libraryFolders.isEmpty))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var clearLibraryRow: some View {
        HStack(spacing: 12) {
            desktopRowIcon("trash")
            VStack(alignment: .leading, spacing: 2) {
                Text("清空音乐库")
                    .font(.system(size: 13))
                Text("当前共 \(player.songs.count) 首歌曲；清空后歌曲、播放列表与自建歌单都会被移除，文件夹保留")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 12)
            Button("清空") {
                showClearLibraryConfirm = true
            }
            .controlSize(.small)
            .tint(.red)
            .disabled(player.songs.isEmpty)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - 单行：动作名 + 快捷键录制按钮 + 恢复默认

    private func shortcutRow(for action: ShortcutAction) -> some View {
        let isRecording = store.recordingAction == action
        let customized = store.isCustomized(action)

        return HStack(spacing: 12) {
            Image(systemName: action.iconName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.caramel)
                .frame(width: 18)

            Text(action.title)
                .font(.system(size: 13))

            Spacer(minLength: 12)

            recorderButton(for: action, isRecording: isRecording)

            Button {
                store.resetToDefault(action)
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 22, height: 22)
                    .hoverHighlight(cornerRadius: 5)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(customized ? 1 : 0)
            .disabled(!customized)
            .help("恢复该项默认快捷键")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    /// 快捷键录制按钮：点击进入捕获状态，按下任意组合键即写入
    private func recorderButton(for action: ShortcutAction, isRecording: Bool) -> some View {
        let combo = store.combo(for: action)
        let text = isRecording ? "请按新快捷键…" : (combo?.display ?? "未设置")

        return Button {
            if isRecording { store.cancelRecording() } else { store.beginRecording(action) }
        } label: {
            Text(text)
                .font(.system(size: 12, weight: isRecording ? .semibold : .medium, design: .rounded))
                .foregroundStyle(isRecording ? Theme.caramel : (combo == nil ? Theme.secondary : Color.primary))
                .lineLimit(1)
                .frame(minWidth: 96)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .hoverHighlight(cornerRadius: 7)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(isRecording ? Theme.caramel.opacity(0.12) : Color.primary.opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(
                            isRecording ? Theme.caramel.opacity(0.85) : Color.primary.opacity(0.10),
                            lineWidth: isRecording ? 1.5 : 1
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .help(isRecording ? "按下新的快捷键组合，Esc 取消" : "点击后按下新的快捷键组合")
    }

    // MARK: - 导入面板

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

// MARK: - 外观预览缩略图

/// 外观卡片里的预览缩略图：壁纸背景上画一个小窗口
/// - 浅色：整窗浅色；深色：整窗深色；自动：左半浅色 + 右半深色
private struct AppearanceThumbnail: View {

    let mode: AppearanceSettings.Mode

    var body: some View {
        ZStack {
            // 壁纸背景
            LinearGradient(colors: [Color.purple.opacity(0.8),
                                    Color.blue.opacity(0.75),
                                    Color.green.opacity(0.65)],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)

            switch mode {
            case .light:
                windowPane(dark: false)
            case .dark:
                windowPane(dark: true)
            case .auto:
                ZStack {
                    windowPane(dark: false)
                    windowPane(dark: true)
                        .mask(
                            HStack(spacing: 0) {
                                Color.clear.frame(maxWidth: .infinity)
                                Color.black.frame(maxWidth: .infinity)
                            }
                        )
                }
            }
        }
        .frame(width: 112, height: 76)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    /// 小窗口：标题栏（红黄绿三点）+ 侧栏 + 内容区（一个蓝色强调块）
    private func windowPane(dark: Bool) -> some View {
        let content = dark ? Color(white: 0.13) : Color.white
        let sidebar = dark ? Color(white: 0.07) : Color(white: 0.95)
        return VStack(spacing: 0) {
            HStack(spacing: 3) {
                Circle().fill(Color.red).frame(width: 4, height: 4)
                Circle().fill(Color.yellow).frame(width: 4, height: 4)
                Circle().fill(Color.green).frame(width: 4, height: 4)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .padding(.top, 6)
            .padding(.bottom, 5)

            HStack(spacing: 0) {
                sidebar.frame(width: 15)
                ZStack(alignment: .topLeading) {
                    content
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.blue)
                        .frame(width: 26, height: 9)
                        .padding(5)
                }
            }
        }
        .background(content)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .padding(8)
    }
}
