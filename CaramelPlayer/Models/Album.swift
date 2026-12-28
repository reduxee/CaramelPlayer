import Foundation

/// 专辑：把歌曲按「专辑」标签分组后的结果
struct Album: Identifiable, Hashable {

    /// 分组键（专辑名）
    let id: String
    /// 专辑名
    let name: String
    /// 主要艺术家（专辑内出现最多的歌手）
    let artist: String
    /// 专辑内的歌曲（按歌名拼音排序）
    let songs: [Song]

    /// 歌曲数
    var songCount: Int { songs.count }

    /// 专辑总时长（秒）
    var totalDuration: TimeInterval { songs.reduce(0) { $0 + $1.duration } }

    /// 取封面用的代表歌曲（第一首）
    var coverSong: Song? { songs.first }
}

/// 专辑分组：把曲库歌曲按专辑名归类
enum AlbumGrouper {

    /// 按专辑名分组；专辑按拼音首字母排序，专辑内歌曲按歌名拼音排序
    static func albums(from songs: [Song]) -> [Album] {
        var buckets: [String: [Song]] = [:]
        for song in songs {
            let trimmed = song.album.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = trimmed.isEmpty ? "未知专辑" : trimmed
            buckets[key, default: []].append(song)
        }

        return SongSorter.sortedNames(Array(buckets.keys)).map { name in
            let list = SongSorter.sorted(buckets[name] ?? [])
            return Album(id: name, name: name, artist: mainArtist(of: list), songs: list)
        }
    }

    /// 一组歌里出现最多的歌手
    private static func mainArtist(of songs: [Song]) -> String {
        var counts: [String: Int] = [:]
        for song in songs {
            let artist = song.artist.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !artist.isEmpty else { continue }
            counts[artist, default: 0] += 1
        }
        let best = counts.max { lhs, rhs in
            lhs.value == rhs.value ? lhs.key > rhs.key : lhs.value < rhs.value
        }
        return best?.key ?? "未知歌手"
    }
}

// MARK: - 艺术家

/// 艺术家：把歌曲按「歌手」标签分组后的结果
struct Artist: Identifiable, Hashable {

    /// 分组键（歌手名）
    let id: String
    /// 歌手名
    let name: String
    /// 该歌手的歌曲（按歌名拼音排序）
    let songs: [Song]

    var songCount: Int { songs.count }

    /// 涉及的专辑数
    var albumCount: Int {
        Set(songs.map { $0.album.trimmingCharacters(in: .whitespacesAndNewlines) }).count
    }

    /// 总时长（秒）
    var totalDuration: TimeInterval { songs.reduce(0) { $0 + $1.duration } }

    /// 取封面用的代表歌曲
    var coverSong: Song? { songs.first }
}

/// 艺术家分组：把曲库歌曲按歌手名归类
enum ArtistGrouper {

    /// 按歌手名分组；艺术家按拼音首字母排序，歌手内歌曲按歌名拼音排序
    static func artists(from songs: [Song]) -> [Artist] {
        var buckets: [String: [Song]] = [:]
        for song in songs {
            let trimmed = song.artist.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = trimmed.isEmpty ? "未知歌手" : trimmed
            buckets[key, default: []].append(song)
        }

        return SongSorter.sortedNames(Array(buckets.keys)).map { name in
            Artist(id: name, name: name, songs: SongSorter.sorted(buckets[name] ?? []))
        }
    }
}
