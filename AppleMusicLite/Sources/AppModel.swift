import Foundation
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    let appleMusic = AppleMusicService()
    let nasService = NASService()
    let player = PlayerService()

    @Published var libraryTracks: [Track] = []
    @Published var searchTracks: [Track] = []
    @Published var nasTracks: [UUID: [Track]] = [:]
    @Published var downloadedTracks: [DownloadedTrack] = []
    @Published var nasConfigs: [NASConfig] = []
    @Published var isBusy = false
    @Published var statusMessage = "准备就绪"
    @Published var errorMessage: String?

    private var didBootstrap = false

    init() {
        loadSavedState()
    }

    func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        await loadLibrary()
    }

    func loadLibrary() async {
        await run("正在读取 Apple Music 资料库…") {
            self.libraryTracks = try await self.appleMusic.loadLibrary()
            self.statusMessage = "已载入 \(self.libraryTracks.count) 首资料库曲目"
        }
    }

    func search(term: String) async {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searchTracks = []
            return
        }
        await run("正在搜索…") {
            self.searchTracks = try await self.appleMusic.search(trimmed)
            self.statusMessage = "找到 \(self.searchTracks.count) 首曲目"
        }
    }

    func shuffleLibrary() {
        libraryTracks.shuffle()
        statusMessage = "资料库顺序已随机打乱"
    }

    func addNAS(_ config: NASConfig, password: String) {
        if !password.isEmpty {
            try? SecretStore.shared.save(password, account: config.passwordKey)
        }
        nasConfigs.append(config)
        saveNASConfigs()
        statusMessage = "已添加 NAS 数据源"
    }

    func removeNAS(_ config: NASConfig) {
        nasConfigs.removeAll { $0.id == config.id }
        nasTracks[config.id] = nil
        saveNASConfigs()
    }

    func loadNAS(_ config: NASConfig) async {
        await run("正在读取 \(config.name)…") {
            self.nasTracks[config.id] = try await self.nasService.loadTracks(from: config)
            let count = self.nasTracks[config.id]?.count ?? 0
            self.statusMessage = "\(config.name) 已载入 \(count) 首曲目"
        }
    }

    func play(_ track: Track, config: NASConfig? = nil) async {
        await run("正在播放 \(track.title)…") {
            switch track.source {
            case .appleMusic:
                try await self.appleMusic.play(track)
            case .nas:
                guard let config else { throw AppError.invalidURL }
                let localURL = try await self.download(track, config: config)
                self.player.playLocal(localURL)
            }
            self.statusMessage = "正在播放 \(track.title)"
        }
    }

    func download(_ track: Track, config: NASConfig) async throws -> URL {
        guard track.source == .nas else { throw AppError.appleMusicDownloadUnsupported }
        let request = try nasService.request(for: track, config: config)
        let (temporaryURL, response) = try await URLSession.shared.download(for: request)
        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw AppError.server(status: code)
        }

        let directory = try downloadsDirectory()
        let safeName = track.title.replacingOccurrences(of: "/", with: "_")
        let destination = directory.appendingPathComponent("\(track.id.replacingOccurrences(of: ":", with: "_"))_\(safeName).m4a")
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: temporaryURL, to: destination)

        let item = DownloadedTrack(id: track.id, title: track.title, artist: track.artist, localURL: destination, date: Date())
        downloadedTracks.removeAll { $0.id == item.id }
        downloadedTracks.insert(item, at: 0)
        saveDownloads()
        statusMessage = "已下载 \(track.title)"
        return destination
    }

    func playDownloaded(_ item: DownloadedTrack) {
        guard FileManager.default.fileExists(atPath: item.localURL.path) else {
            errorMessage = "本地文件不存在，请重新从 NAS 下载"
            return
        }
        player.playLocal(item.localURL)
        statusMessage = "正在播放 \(item.title)"
    }

    func resetFavorites() async {
        await run("正在重置我喜欢…") {
            let count = try await self.appleMusic.resetFavorites()
            self.statusMessage = "已重置 \(count) 首我喜欢曲目"
        }
    }

    private func run(_ message: String, operation: @escaping () async throws -> Void) async {
        isBusy = true
        statusMessage = message
        defer { isBusy = false }
        do {
            try await operation()
        } catch {
            errorMessage = error.localizedDescription
            statusMessage = "操作失败"
        }
    }

    private func downloadsDirectory() throws -> URL {
        let base = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let directory = base.appendingPathComponent("AppleMusicLiteDownloads", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func loadSavedState() {
        if let data = UserDefaults.standard.data(forKey: "nas-configs"),
           let values = try? JSONDecoder().decode([NASConfig].self, from: data) {
            nasConfigs = values
        }
        if let data = UserDefaults.standard.data(forKey: "downloaded-tracks"),
           let values = try? JSONDecoder().decode([DownloadedTrack].self, from: data) {
            downloadedTracks = values.filter { FileManager.default.fileExists(atPath: $0.localURL.path) }
        }
    }

    private func saveNASConfigs() {
        guard let data = try? JSONEncoder().encode(nasConfigs) else { return }
        UserDefaults.standard.set(data, forKey: "nas-configs")
    }

    private func saveDownloads() {
        guard let data = try? JSONEncoder().encode(downloadedTracks) else { return }
        UserDefaults.standard.set(data, forKey: "downloaded-tracks")
    }
}
