import SwiftUI
import AppKit

// MARK: - 专辑列表

/// 页面：专辑列表（侧边栏「专辑」）
///
/// 顶部标题区与整窗底色一致，专辑卡片放在白色圆角框里，右侧带字母索引；
/// 点击某张专辑进入专辑详情页；卡片右键可播放全部 / 随机播放 / 加入播放列表 / 收藏全部。
struct AlbumListView: View {

    @ObservedObject private var player = PlayerManager.shared

    /// 按拼音排序后的专辑
    @State private var albums: [Album] = []
    /// 当前打开的专辑（nil = 列表页）
    @State private var selectedAlbum: Album?

    var body: some View {
        Group {
            if let album = selectedAlbum {
                AlbumDetailView(album: album) { selectedAlbum = nil }
            } else {
                gridPage
            }
        }
        .background(Theme.windowBackground)
        .onAppear { rebuild() }
        .onChange(of: player.songs) { _ in
            rebuild()
            // 曲库变化后，已打开的专辑可能不存在了
            if let current = selectedAlbum, !albums.contains(where: { $0.id == current.id }) {
                selectedAlbum = nil
            }
        }
    }

    private var gridPage: some View {
        VStack(spacing: 0) {
            // 顶部标题区（与整窗底色一致）
            HStack(spacing: 12) {
                Text("专辑")
                    .font(.system(size: 16, weight: .semibold))
                Spacer()
                Text("共 \(albums.count) 张专辑")
                    .font(.callout)
                    .foregroundStyle(Theme.secondary)
            }
            .padding(.horizontal, 16)
            .frame(height: 56)

            // 白色圆角框：专辑网格
            Group {
                if albums.isEmpty {
                    emptyState
                } else {
                    albumGrid
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.pageBackground)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var albumGrid: some View {
        let groups = letterGroups
        return ScrollViewReader { proxy in
            // 与歌曲列表一致：左侧滚动区 + 右侧字母索引并排（互不遮挡）
            HStack(spacing: 0) {
                ScrollView(showsIndicators: true) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140, maximum: 210), spacing: 22)],
                              alignment: .leading,
                              spacing: 24) {
                        ForEach(albums) { album in
                            AlbumCard(album: album,
                                      onOpen: { selectedAlbum = album },
                                      onPlayAll: { play(album, mode: .sequential) },
                                      onPlayShuffle: { play(album, mode: .shuffle) },
                                      onAddToQueue: { player.addToQueue(orderedSongs(of: album)) },
                                      onLikeAll: { player.like(orderedSongs(of: album)) })
                                .id(album.id)
                        }
                    }
                    // 先收内边距、再撑满整行：内容不会比可视区宽（否则会横向溢出、滚动条异常）
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    // 悬浮滚动条：滚动时出现、静止后淡出，不占布局宽度
                    .overlayScrollerStyle()
                }

                if groups.count > 1 {
                    LetterIndexBar(groups: groups, proxy: proxy)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "square.stack")
                .font(.system(size: 52))
                .foregroundStyle(Theme.caramel.opacity(0.6))
            Text("还没有专辑")
                .font(.title2)
            Text("在「设置 → 音乐库」中添加文件夹，再点「更新音乐」")
                .font(.callout)
                .foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 字母索引：每个字母的第一张专辑
    private var letterGroups: [LetterGroup<String>] {
        var result: [LetterGroup<String>] = []
        var last: String?
        for album in albums {
            let group = SongSorter.makeEntry(title: album.name).group
            if group != last {
                result.append(LetterGroup(letter: group, target: album.id))
                last = group
            }
        }
        return result
    }

    private func rebuild() {
        albums = AlbumGrouper.albums(from: player.songs)
    }

    /// 专辑内歌曲顺序：有音轨号的按音轨号，没有的保持歌名顺序排在后面
    private func orderedSongs(of album: Album) -> [Song] {
        let _ = player.trackNumberRevision
        return album.songs.enumerated()
            .sorted { lhs, rhs in
                let a = player.trackNumber(for: lhs.element) ?? Int.max
                let b = player.trackNumber(for: rhs.element) ?? Int.max
                if a != b { return a < b }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    /// 播放整张专辑（只影响这次队列，不改全局播放模式）
    private func play(_ album: Album, mode: PlaybackMode) {
        let songs = orderedSongs(of: album)
        guard let first = songs.first else { return }
        player.play(first, from: songs, mode: mode)
    }
}

/// 专辑卡片：封面 + 专辑名 + 艺术家；右键菜单
private struct AlbumCard: View {

    let album: Album
    let onOpen: () -> Void
    let onPlayAll: () -> Void
    let onPlayShuffle: () -> Void
    let onAddToQueue: () -> Void
    let onLikeAll: () -> Void

    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // 封面随列宽伸缩（始终保持正方形），把整行铺满
            FlexibleCover(song: album.coverSong)

            Text(album.name)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text(album.artist)
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(isHovering ? 0.82 : 1)
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering }
        }
        .onTapGesture(perform: onOpen)
        .contextMenu {
            Button("播放全部", action: onPlayAll)
            Button("随机播放", action: onPlayShuffle)
            Divider()
            Button("添加到播放列表", action: onAddToQueue)
            Button("收藏全部歌曲", action: onLikeAll)
        }
        .help("打开专辑「\(album.name)」")
    }
}

// MARK: - 艺术家列表

/// 页面：艺术家列表（侧边栏「艺术家」）
struct ArtistListView: View {

    @ObservedObject private var player = PlayerManager.shared

    @State private var artists: [Artist] = []
    @State private var selectedArtist: Artist?

    var body: some View {
        Group {
            if let artist = selectedArtist {
                ArtistDetailView(artist: artist) { selectedArtist = nil }
            } else {
                gridPage
            }
        }
        .background(Theme.windowBackground)
        .onAppear { rebuild() }
        .onChange(of: player.songs) { _ in
            rebuild()
            if let current = selectedArtist, !artists.contains(where: { $0.id == current.id }) {
                selectedArtist = nil
            }
        }
    }

    private var gridPage: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("艺术家")
                    .font(.system(size: 16, weight: .semibold))
                Spacer()
                Text("共 \(artists.count) 位艺术家")
                    .font(.callout)
                    .foregroundStyle(Theme.secondary)
            }
            .padding(.horizontal, 16)
            .frame(height: 56)

            Group {
                if artists.isEmpty {
                    emptyState
                } else {
                    artistGrid
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.pageBackground)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var artistGrid: some View {
        let groups = letterGroups
        return ScrollViewReader { proxy in
            // 与歌曲列表一致：左侧滚动区 + 右侧字母索引并排（互不遮挡）
            HStack(spacing: 0) {
                ScrollView(showsIndicators: true) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140, maximum: 210), spacing: 22)],
                              alignment: .leading,
                              spacing: 24) {
                        ForEach(artists) { artist in
                            ArtistCard(artist: artist,
                                       onOpen: { selectedArtist = artist },
                                       onPlayAll: { play(artist, mode: .sequential) },
                                       onPlayShuffle: { play(artist, mode: .shuffle) },
                                       onAddToQueue: { player.addToQueue(artist.songs) },
                                       onLikeAll: { player.like(artist.songs) })
                                .id(artist.id)
                        }
                    }
                    // 先收内边距、再撑满整行：内容不会比可视区宽（否则会横向溢出、滚动条异常）
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .overlayScrollerStyle()
                }

                if groups.count > 1 {
                    LetterIndexBar(groups: groups, proxy: proxy)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "person.wave.2")
                .font(.system(size: 52))
                .foregroundStyle(Theme.caramel.opacity(0.6))
            Text("还没有艺术家")
                .font(.title2)
            Text("在「设置 → 音乐库」中添加文件夹，再点「更新音乐」")
                .font(.callout)
                .foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var letterGroups: [LetterGroup<String>] {
        var result: [LetterGroup<String>] = []
        var last: String?
        for artist in artists {
            let group = SongSorter.makeEntry(title: artist.name).group
            if group != last {
                result.append(LetterGroup(letter: group, target: artist.id))
                last = group
            }
        }
        return result
    }

    private func rebuild() {
        artists = ArtistGrouper.artists(from: player.songs)
    }

    private func play(_ artist: Artist, mode: PlaybackMode) {
        guard let first = artist.songs.first else { return }
        player.play(first, from: artist.songs, mode: mode)
    }
}

/// 艺术家卡片：圆形封面 + 歌手名 + 歌曲数；右键菜单
private struct ArtistCard: View {

    let artist: Artist
    let onOpen: () -> Void
    let onPlayAll: () -> Void
    let onPlayShuffle: () -> Void
    let onAddToQueue: () -> Void
    let onLikeAll: () -> Void

    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 8) {
            // 圆形封面随列宽伸缩，把整行铺满
            FlexibleCover(song: artist.coverSong, circle: true)

            Text(artist.name)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text("\(artist.songCount) 首歌曲")
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .opacity(isHovering ? 0.82 : 1)
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering }
        }
        .onTapGesture(perform: onOpen)
        .contextMenu {
            Button("播放全部", action: onPlayAll)
            Button("随机播放", action: onPlayShuffle)
            Divider()
            Button("添加到播放列表", action: onAddToQueue)
            Button("收藏全部歌曲", action: onLikeAll)
        }
        .help("打开艺术家「\(artist.name)」")
    }
}

// MARK: - 随列宽伸缩的封面

/// 卡片封面：宽度跟随网格列宽（始终保持正方形），把整行铺满
private struct FlexibleCover: View {

    let song: Song?
    /// 圆形（艺术家卡片）
    var circle: Bool = false

    @ObservedObject private var player = PlayerManager.shared

    var body: some View {
        // 依赖 artworkRevision：封面异步加载完成后触发重绘
        let _ = player.artworkRevision

        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                ZStack {
                    if let song, let image = player.artwork(for: song) {
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Rectangle()
                            .fill(Theme.caramel.opacity(0.18))
                        Image(systemName: "music.note")
                            .font(.system(size: 24))
                            .foregroundStyle(Theme.caramel.opacity(0.8))
                    }
                }
            }
            .clipShape(CoverShape(circle: circle))
    }
}

/// 封面裁切形状：方形圆角 / 圆形
private struct CoverShape: Shape {

    var circle: Bool

    func path(in rect: CGRect) -> Path {
        circle ? Path(ellipseIn: rect)
               : Path(roundedRect: rect, cornerRadius: 6, style: .continuous)
    }
}

// MARK: - 详情页（专辑 / 艺术家共用）

/// 详情页头部的一格信息（歌曲 / 时长 / 年份 …）
struct DetailInfoItem: Identifiable {
    let title: String
    let value: String
    var id: String { title }
}

/// 专辑详情 / 艺术家详情共用页面：
/// 顶部返回条 → 封面 + 信息 + 「播放全部 / 随机播放」→ 白色圆角框里的歌曲列表
struct MusicDetailView: View {

    /// 顶部标题（「专辑」/「艺术家」）
    let pageTitle: String
    /// 大标题（专辑名 / 歌手名）
    let title: String
    /// 副标题（艺术家 / 歌曲数）
    let subtitle: String
    let coverSong: Song?
    let infoItems: [DetailInfoItem]
    /// 已排好序的歌曲
    let songs: [Song]
    /// 音轨号（没有的显示行号）
    let trackNumbers: [UUID: Int]
    /// 双击某一行时的播放队列
    let queue: [Song]
    let onBack: () -> Void
    let onPlayAll: () -> Void
    let onPlayShuffle: () -> Void
    let onAddAllToQueue: () -> Void
    let onLikeAll: () -> Void

    @ObservedObject private var player = PlayerManager.shared

    var body: some View {
        VStack(spacing: 0) {
            // 顶部返回条
            HStack(spacing: 8) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 26, height: 26)
                        .hoverHighlight(cornerRadius: 6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("返回列表")

                Text(pageTitle)
                    .font(.system(size: 16, weight: .semibold))
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 56)

            header
                .padding(.horizontal, 20)
                .padding(.bottom, 18)

            songBox
        }
        .background(Theme.windowBackground)
    }

    // MARK: - 头部：封面 + 信息 + 按钮

    private var header: some View {
        HStack(alignment: .top, spacing: 24) {
            if let song = coverSong {
                ArtworkThumb(song: song, size: 180)
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Theme.caramel.opacity(0.18))
                    .frame(width: 180, height: 180)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.system(size: 22, weight: .bold))
                    .lineLimit(2)

                Text(subtitle)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)

                HStack(spacing: 22) {
                    ForEach(infoItems) { item in
                        infoItem(title: item.title, value: item.value)
                    }
                }
                .padding(.top, 2)

                HStack(spacing: 10) {
                    pillButton(title: "播放全部", icon: "play.fill", action: onPlayAll)
                    pillButton(title: "随机播放", icon: "shuffle", action: onPlayShuffle)
                }
                .padding(.top, 4)
            }

            Spacer(minLength: 0)
        }
        .contextMenu {
            Button("播放全部", action: onPlayAll)
            Button("随机播放", action: onPlayShuffle)
            Divider()
            Button("添加到播放列表", action: onAddAllToQueue)
            Button("收藏全部歌曲", action: onLikeAll)
        }
    }

    private func infoItem(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondary)
            Text(value)
                .font(.system(size: 13, weight: .medium))
        }
    }

    private func pillButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(Capsule().fill(Theme.caramel))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 歌曲列表（白色圆角框）

    private var songBox: some View {
        ScrollView(showsIndicators: true) {
            LazyVStack(spacing: 0) {
                ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
                    DetailSongRow(song: song,
                                  number: trackNumbers[song.id] ?? (index + 1),
                                  isCurrent: player.currentSong?.id == song.id,
                                  isPlaying: player.isPlaying,
                                  isLiked: player.isLiked(song),
                                  queue: queue)
                        .id(song.id)
                }
            }
            .padding(.vertical, 6)
            // 悬浮滚动条：滚动时出现、静止后淡出，不占布局宽度
            .overlayScrollerStyle()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.pageBackground)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// 总时长文案：x 小时 y 分 / y 分 z 秒 / z 秒
    static func durationText(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 { return "\(hours) 小时 \(minutes) 分" }
        if minutes > 0 { return "\(minutes) 分 \(secs) 秒" }
        return "\(secs) 秒"
    }
}

/// 详情页歌曲行：序号（音轨号）/ 歌曲名 / 艺术家 / 时长；双击在当前队列内播放
///
/// 与歌曲列表一样，行内不观察 PlayerManager（避免播放时反复重绘导致右键菜单闪烁），
/// 收藏状态由父视图传入，操作直接调 `PlayerManager.shared`。
private struct DetailSongRow: View {

    let song: Song
    let number: Int
    let isCurrent: Bool
    let isPlaying: Bool
    let isLiked: Bool
    let queue: [Song]

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 12) {
            // 序号；正在播放时换成跳动音柱
            ZStack {
                if isCurrent && isPlaying {
                    PlayingBars(color: Theme.caramel, barHeight: 12)
                } else {
                    Text("\(number)")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(Theme.secondary)
                }
            }
            .frame(width: 26)

            Text(song.title)
                .font(.callout)
                .lineLimit(1)
                .foregroundStyle(isCurrent ? Theme.caramel : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(song.artist)
                .font(.callout)
                .lineLimit(1)
                .foregroundStyle(Theme.secondary)
                .frame(width: 170, alignment: .leading)

            Text(song.duration > 0 ? Theme.formatTime(song.duration) : "--:--")
                .font(.callout)
                .monospacedDigit()
                .foregroundStyle(Theme.secondary)
                .frame(width: 64, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isCurrent
                      ? Theme.caramel.opacity(0.14)
                      : (isHovering ? Theme.hoverFill : Color.clear))
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering }
        }
        .onTapGesture(count: 2) {
            PlayerManager.shared.play(song, from: queue)
        }
        .contextMenu {
            Button("添加到播放列表") {
                PlayerManager.shared.addToQueue(song)
            }
            Button(isLiked ? "取消收藏" : "收藏到我喜欢的音乐") {
                PlayerManager.shared.toggleLike(song)
            }
        }
        .help("双击播放")
        .padding(.horizontal, 8)
    }
}

// MARK: - 专辑详情

/// 页面：专辑详情
struct AlbumDetailView: View {

    let album: Album
    let onBack: () -> Void

    @ObservedObject private var player = PlayerManager.shared
    /// 发行年份（按需读取，读不到显示「—」）
    @State private var year: Int?

    /// 按音轨号排序（没有音轨号的保持原顺序排在后面）
    private var orderedSongs: [Song] {
        let _ = player.trackNumberRevision
        return album.songs.enumerated()
            .sorted { lhs, rhs in
                let a = player.trackNumber(for: lhs.element) ?? Int.max
                let b = player.trackNumber(for: rhs.element) ?? Int.max
                if a != b { return a < b }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    private var trackNumbers: [UUID: Int] {
        var result: [UUID: Int] = [:]
        for song in album.songs {
            if let number = player.trackNumber(for: song) { result[song.id] = number }
        }
        return result
    }

    var body: some View {
        let songs = orderedSongs
        return MusicDetailView(
            pageTitle: "专辑",
            title: album.name,
            subtitle: album.artist,
            coverSong: album.coverSong,
            infoItems: [
                DetailInfoItem(title: "歌曲", value: "\(album.songCount) 首"),
                DetailInfoItem(title: "时长", value: MusicDetailView.durationText(album.totalDuration)),
                DetailInfoItem(title: "年份", value: year.map(String.init) ?? "—")
            ],
            songs: songs,
            trackNumbers: trackNumbers,
            queue: songs,
            onBack: onBack,
            // 只影响这次队列，不改用户原本选的全局播放模式
            onPlayAll: {
                guard let first = songs.first else { return }
                player.play(first, from: songs, mode: .sequential)
            },
            onPlayShuffle: {
                guard let first = songs.first else { return }
                player.play(first, from: songs, mode: .shuffle)
            },
            onAddAllToQueue: { player.addToQueue(songs) },
            onLikeAll: { player.like(songs) }
        )
        .task {
            // 年份只读这张专辑的代表歌曲，读不到就留空
            if year == nil, let url = album.coverSong?.fileURL {
                year = await SongMetadataReader.readYear(from: url)
            }
            // 音轨号按需读取（已缓存的跳过），读完后会自动重新排序
            await player.loadTrackNumbers(for: album.songs)
        }
    }
}

// MARK: - 艺术家详情

/// 页面：艺术家详情
struct ArtistDetailView: View {

    let artist: Artist
    let onBack: () -> Void

    @ObservedObject private var player = PlayerManager.shared

    var body: some View {
        MusicDetailView(
            pageTitle: "艺术家",
            title: artist.name,
            subtitle: "\(artist.songCount) 首歌曲",
            coverSong: artist.coverSong,
            infoItems: [
                DetailInfoItem(title: "歌曲", value: "\(artist.songCount) 首"),
                DetailInfoItem(title: "专辑", value: "\(artist.albumCount) 张"),
                DetailInfoItem(title: "时长", value: MusicDetailView.durationText(artist.totalDuration))
            ],
            songs: artist.songs,
            trackNumbers: [:],
            queue: artist.songs,
            onBack: onBack,
            onPlayAll: {
                guard let first = artist.songs.first else { return }
                player.play(first, from: artist.songs, mode: .sequential)
            },
            onPlayShuffle: {
                guard let first = artist.songs.first else { return }
                player.play(first, from: artist.songs, mode: .shuffle)
            },
            onAddAllToQueue: { player.addToQueue(artist.songs) },
            onLikeAll: { player.like(artist.songs) }
        )
    }
}
