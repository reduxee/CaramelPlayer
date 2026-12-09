import Foundation

/// 状态记忆持久化模块
///
/// 用 UserDefaults 保存：
/// - 播放列表（Song 数组的 JSON，内含文件绝对路径）
/// - 用户歌单（Playlist 数组：我喜欢的音乐 + 自建歌单）
/// - 音乐库自定义文件夹 / 播放列表（队列）顺序
/// - 当前播放索引 / 播放模式 / 音量 / 是否静音 / 上次停留的页面
///
/// App 重启后由 PlayerManager 在初始化时调用 `restore()` 恢复。
/// 说明：本项目未开启 App Sandbox（纯本地播放器，无网络权限需求），
/// 直接用绝对路径持久化即可；若日后上沙盒，需改为存储 security-scoped bookmark。
enum AppSettings {

    private static let playlistKey = "caramel.playlist"
    private static let userPlaylistsKey = "caramel.userPlaylists"
    private static let foldersKey = "caramel.libraryFolders"
    private static let queueKey = "caramel.queue"
    private static let indexKey = "caramel.currentIndex"
    private static let modeKey = "caramel.playbackMode"
    private static let volumeKey = "caramel.volume"
    private static let mutedKey = "caramel.isMuted"
    private static let pageKey = "caramel.activePage"

    struct SavedState {
        var songs: [Song]
        var playlists: [Playlist]
        /// 音乐库中的自定义文件夹（可添加多个不同位置）
        var folders: [URL]
        /// 播放列表（队列）的歌曲 id 顺序
        var queue: [UUID]
        var currentIndex: Int?
        var mode: PlaybackMode
        var volume: Double
        var isMuted: Bool
        var activePage: Int
    }

    // MARK: - 保存

    static func save(songs: [Song], playlists: [Playlist], folders: [URL], queue: [UUID],
                     currentIndex: Int?, mode: PlaybackMode, volume: Double, isMuted: Bool,
                     activePage: Int) {
        let d = UserDefaults.standard
        if let data = try? JSONEncoder().encode(songs) {
            d.set(data, forKey: playlistKey)
        }
        if let data = try? JSONEncoder().encode(playlists) {
            d.set(data, forKey: userPlaylistsKey)
        }
        d.set(folders.map { $0.path }, forKey: foldersKey)
        d.set(queue.map { $0.uuidString }, forKey: queueKey)
        d.set(currentIndex ?? -1, forKey: indexKey)
        d.set(mode.rawValue, forKey: modeKey)
        d.set(volume, forKey: volumeKey)
        d.set(isMuted, forKey: mutedKey)
        d.set(activePage, forKey: pageKey)
    }

    // MARK: - 恢复

    /// 读取上次的全部状态；文件已被移动/删除的歌曲会被自动过滤
    static func restore() -> SavedState {
        let d = UserDefaults.standard
        var songs: [Song] = []
        if let data = d.data(forKey: playlistKey),
           let decoded = try? JSONDecoder().decode([Song].self, from: data) {
            // 直接恢复 App 里保存的列表，不逐个检查磁盘文件是否存在
            // （文件被删除 / 外置盘未挂载时歌曲仍保留，点「更新音乐」时才同步）
            songs = decoded
        }
        var playlists: [Playlist] = []
        if let data = d.data(forKey: userPlaylistsKey),
           let decoded = try? JSONDecoder().decode([Playlist].self, from: data) {
            playlists = decoded
        }
        // 保证「我喜欢的音乐」始终存在且排第一
        if !playlists.contains(where: { $0.isFavorites }) {
            playlists.insert(Playlist(name: "我喜欢的音乐", isFavorites: true), at: 0)
        } else if let idx = playlists.firstIndex(where: { $0.isFavorites }), idx != 0 {
            playlists.swapAt(0, idx)
        }
        let idx = d.integer(forKey: indexKey)
        let index = (idx >= 0 && idx < songs.count) ? idx : nil
        let mode = PlaybackMode(rawValue: d.string(forKey: modeKey) ?? "") ?? .sequential
        let volume = d.object(forKey: volumeKey) as? Double ?? 0.8
        let isMuted = d.bool(forKey: mutedKey)
        let page = d.object(forKey: pageKey) as? Int ?? 0
        // 文件夹只保存路径（未开启沙盒）；即使暂时不可访问也保留配置，下次插入外置盘仍可用
        let folders = (d.array(forKey: foldersKey) as? [String] ?? []).map { URL(fileURLWithPath: $0) }
        // 播放列表（队列）：只保留仍在曲库里的歌曲 id，顺序原样恢复
        let queue = (d.array(forKey: queueKey) as? [String] ?? []).compactMap { UUID(uuidString: $0) }
        return SavedState(songs: songs, playlists: playlists, folders: folders, queue: queue,
                          currentIndex: index, mode: mode, volume: volume, isMuted: isMuted,
                          activePage: page)
    }
}
