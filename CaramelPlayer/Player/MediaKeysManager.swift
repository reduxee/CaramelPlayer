import Foundation
import AVFoundation
import AppKit
import MediaPlayer

/// 全局媒体按键管理器
///
/// 通过 MediaPlayer 的 MPRemoteCommandCenter 接入 macOS 原生媒体按键：
/// - 键盘 / Touch Bar / 耳机线控上的 播放、暂停、上一首、下一首（F8 / F7 / F9）
/// - 控制中心（Control Center）里的播放控件与进度条拖动
///
/// 【为什么需要静音保活】
/// macOS 只把媒体键路由给「当前正在播放的 App」。如果本 App 这次会话里还没播放过任何音频，
/// 系统不知道该把按键交给谁，F8 就会打开默认的 Apple Music，F7 / F9 则毫无反应。
/// 因此启动时用一段 1 秒的静音音频循环播放（音量为 0、听不到任何声音），
/// 让本 App 始终占据「正在播放」的位置，媒体键才会稳定地交给我们。
final class MediaKeysManager {

    static let shared = MediaKeysManager()
    private var isActivated = false

    /// 静音保活播放器（始终以 0 音量循环播放静音片段）
    private var keepAlivePlayer: AVQueuePlayer?
    private var keepAliveLooper: AVPlayerLooper?

    private init() {}

    /// 挂载全部远程命令回调 + 启动静音保活（幂等，重复调用无副作用）
    func activate() {
        guard !isActivated else { return }
        isActivated = true

        let center = MPRemoteCommandCenter.shared()

        // 播放 / 暂停 / 切换（PlayerManager 是 @MainActor 单例，回调内用 Task 切主线程访问）
        center.playCommand.addTarget { _ in
            Task { @MainActor in
                let player = PlayerManager.shared
                if !player.isPlaying { player.togglePlayPause() }
            }
            return .success
        }
        center.pauseCommand.addTarget { _ in
            Task { @MainActor in
                let player = PlayerManager.shared
                if player.isPlaying { player.togglePlayPause() }
            }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { _ in
            Task { @MainActor in PlayerManager.shared.togglePlayPause() }
            return .success
        }

        // 上一首 / 下一首
        center.previousTrackCommand.addTarget { _ in
            Task { @MainActor in PlayerManager.shared.previous() }
            return .success
        }
        center.nextTrackCommand.addTarget { _ in
            Task { @MainActor in PlayerManager.shared.next() }
            return .success
        }

        // 控制中心进度条拖动（changePlaybackPosition）
        center.changePlaybackPositionCommand.addTarget { event in
            guard let positionEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let seconds = positionEvent.positionTime
            Task { @MainActor in PlayerManager.shared.seek(to: seconds) }
            return .success
        }

        // 静音保活：启动即接管媒体会话；回到前台时再确认一次
        startKeepAlive()
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.startKeepAlive()
        }
    }

    // MARK: - 静音保活

    private func startKeepAlive() {
        guard let url = Self.silentAudioURL else { return }
        if keepAlivePlayer == nil {
            let player = AVQueuePlayer()
            player.volume = 0
            player.isMuted = true
            keepAlivePlayer = player
            keepAliveLooper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        }
        keepAlivePlayer?.play()
    }

    /// 1 秒 16bit 单声道静音 WAV（写进临时目录，只生成一次）
    private static let silentAudioURL: URL? = {
        let sampleRate: UInt32 = 44_100
        let dataSize = Int(sampleRate) * 2 // 1 秒 × 16bit 单声道
        var data = Data()

        func appendUInt32(_ value: UInt32) {
            var v = value.littleEndian
            withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
        }
        func appendUInt16(_ value: UInt16) {
            var v = value.littleEndian
            withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
        }
        func appendASCII(_ text: String) {
            data.append(contentsOf: Array(text.utf8))
        }

        // RIFF / WAVE 头
        appendASCII("RIFF")
        appendUInt32(UInt32(36 + dataSize))
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendUInt32(16)          // fmt 块长度
        appendUInt16(1)           // PCM
        appendUInt16(1)           // 单声道
        appendUInt32(sampleRate)
        appendUInt32(sampleRate * 2) // 字节率
        appendUInt16(2)           // 块对齐
        appendUInt16(16)          // 位深
        appendASCII("data")
        appendUInt32(UInt32(dataSize))
        data.append(Data(count: dataSize)) // 全 0 = 静音

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("caramel-silent-keepalive.wav")
        do {
            try data.write(to: url)
            return url
        } catch {
            return nil
        }
    }()
}
