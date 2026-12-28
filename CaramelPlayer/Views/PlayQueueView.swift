import SwiftUI
import AppKit

/// 播放列表面板：展示**当前播放队列**（与歌曲列表分开）
///
/// 每行：上方歌曲名，下方「艺术家 - 专辑名」，右侧播放时长；
/// 点击某一行即在队列内播放该歌曲；当前播放行高亮并自动滚动到可见位置。
/// 顶部右侧可清空列表（需二次确认），左下角显示「当前播放第几首 / 共几首」。
struct PlayQueueView: View {

    @ObservedObject private var player = PlayerManager.shared

    /// 清空播放列表的二次确认弹窗
    @State private var showClearConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.5)

            if player.queueSongs.isEmpty {
                emptyState
            } else {
                queueList
            }

            Divider().opacity(0.5)
            footer
        }
        .frame(width: 340, height: 430)
        .background(Theme.pageBackground)
        .alert("清空播放列表", isPresented: $showClearConfirm) {
            Button("清空", role: .destructive) { player.clearQueue() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将清空播放列表中的 \(player.queueSongs.count) 首歌曲，并停止当前播放。")
        }
    }

    // MARK: - 顶部（标题 + 右侧清空按钮）

    private var header: some View {
        HStack(spacing: 8) {
            Text("播放列表")
                .font(.system(size: 14, weight: .semibold))
            Spacer()
            Button("清空") {
                showClearConfirm = true
            }
            .controlSize(.small)
            .disabled(player.queueSongs.isEmpty)
        }
        .padding(.horizontal, 14)
        .frame(height: 40)
    }

    // MARK: - 左下角：当前播放第几首 / 共几首

    private var footer: some View {
        HStack {
            Text(footerText)
                .font(.caption)
                .foregroundStyle(Theme.secondary)
            Spacer()
        }
        .padding(.horizontal, 14)
        .frame(height: 32)
    }

    private var footerText: String {
        let songs = player.queueSongs
        let total = songs.count
        guard total > 0 else { return "共 0 首" }
        if let pos = songs.firstIndex(where: { $0.id == player.currentSong?.id }) {
            return "当前播放第 \(pos + 1) 首 / 共 \(total) 首"
        }
        return "共 \(total) 首"
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "music.note.list")
                .font(.system(size: 28))
                .foregroundStyle(Theme.caramel.opacity(0.6))
            Text("播放列表是空的")
                .font(.callout)
            Text("在歌曲列表里播放任意歌曲即可生成")
                .font(.caption)
                .foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 列表

    private var queueList: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: true) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(player.queueSongs.enumerated()), id: \.element.id) { index, song in
                        QueueRow(song: song,
                                 isCurrent: player.currentSong?.id == song.id,
                                 position: index)
                            .id(song.id)
                    }
                }
                .padding(.vertical, 6)
                // 悬浮滚动条：滚动时出现、静止后淡出，不占布局宽度
                .overlayScrollerStyle()
            }
            // 打开面板时定位到正在播放的歌曲
            .onAppear {
                guard let id = player.currentSong?.id else { return }
                DispatchQueue.main.async { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }
}

/// 播放列表单行：歌曲名 / 艺术家 - 专辑名 / 右侧时长
private struct QueueRow: View {

    let song: Song
    let isCurrent: Bool
    let position: Int

    @ObservedObject private var player = PlayerManager.shared
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(song.title)
                    .font(.system(size: 13, weight: isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? Theme.caramel : .primary)
                    .lineLimit(1)

                Text("\(song.artist) - \(song.album)")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(song.duration > 0 ? Theme.formatTime(song.duration) : "--:--")
                .font(.system(size: 11))
                .monospacedDigit()
                .foregroundStyle(Theme.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(isCurrent
                      ? Theme.caramel.opacity(0.14)
                      : (isHovering ? Theme.hoverFill : Color.clear))
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering }
        }
        .onTapGesture {
            player.playQueueItem(at: position)
        }
        .help("播放这首")
        .padding(.horizontal, 8)
    }
}
