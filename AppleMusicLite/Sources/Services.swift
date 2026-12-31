import AVFoundation
import Foundation
import MusicKit

enum AppError: LocalizedError {
    case authorizationDenied
    case invalidURL
    case invalidManifest
    case server(status: Int)
    case appleMusicSongUnavailable
    case appleMusicDownloadUnsupported

    var errorDescription: String? {
        switch self {
        case .authorizationDenied:
            return "没有获得 Apple Music 资料库权限"
        case .invalidURL:
            return "URL 格式不正确"
        case .invalidManifest:
            return "NAS 清单格式不正确"
        case let .server(status):
            return "服务器返回 HTTP \(status)"
        case .appleMusicSongUnavailable:
            return "没有找到可以播放的 Apple Music 曲目"
        case .appleMusicDownloadUnsupported:
            return "Apple Music 受 DRM 保护，不能导出为本地音频文件"
        }
    }
}

@MainActor
final class AppleMusicService {
    private let favoritesURL = URL(string: "https://api.music.apple.com/v1/me/favorites")!

    func requestAuthorization() async throws {
        let status = await MusicAuthorization.request()
        guard status == .authorized else { throw AppError.authorizationDenied }
    }

    func loadLibrary() async throws -> [Track] {
        try await requestAuthorization()
        var request = MusicLibraryRequest<Song>()
        request.limit = 1000
        let response = try await request.response()
        return response.items.map(Track.init(song:))
    }

    func search(_ term: String) async throws -> [Track] {
        try await requestAuthorization()
        var request = MusicCatalogSearchRequest(term: term, types: [Song.self])
        request.limit = 50
        let response = try await request.response()
        return response.songs.map(Track.init(song:))
    }

    func play(_ track: Track) async throws {
        guard let appleSongID = track.appleSongID else {
            throw AppError.appleMusicSongUnavailable
        }
        let request = MusicCatalogResourceRequest<Song>(matching: \.id, equalTo: MusicItemID(appleSongID))
        let response = try await request.response()
        guard let song = response.items.first else { throw AppError.appleMusicSongUnavailable }
        let player = ApplicationMusicPlayer.shared
        player.queue = [song]
        try await player.play()
    }

    func resetFavorites() async throws -> Int {
        try await requestAuthorization()
        var nextURL: URL? = favoritesURL.appending(queryItems: [
            URLQueryItem(name: "types", value: "songs"),
            URLQueryItem(name: "limit", value: "100")
        ])
        var ids: [String] = []

        while let pageURL = nextURL {
            var request = URLRequest(url: pageURL)
            request.httpMethod = "GET"
            let response = try await MusicDataRequest(urlRequest: request).response()
            let page = try JSONDecoder().decode(FavoritePage.self, from: response.data)
            ids.append(contentsOf: page.data.map(\.id))
            nextURL = page.next.flatMap(URL.init(string:))
        }

        for id in ids {
            var request = URLRequest(url: favoritesURL.appendingPathComponent(id))
            request.httpMethod = "DELETE"
            _ = try await MusicDataRequest(urlRequest: request).response()
        }
        return ids.count
    }
}

private struct FavoritePage: Decodable {
    struct Entry: Decodable { let id: String }
    let data: [Entry]
    let next: String?
}

@MainActor
final class NASService {
    func loadTracks(from config: NASConfig) async throws -> [Track] {
        guard let baseURL = URL(string: config.baseURL), let manifestURL = URL(string: config.manifestPath, relativeTo: baseURL) else {
            throw AppError.invalidURL
        }
        let request = authorizedRequest(url: manifestURL, config: config)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw AppError.server(status: 0) }
        guard (200..<300).contains(http.statusCode) else { throw AppError.server(status: http.statusCode) }
        let decoder = JSONDecoder()
        let items: [NASManifestItem]
        if let manifest = try? decoder.decode(NASManifest.self, from: data) {
            items = manifest.tracks
        } else if let array = try? decoder.decode([NASManifestItem].self, from: data) {
            items = array
        } else {
            throw AppError.invalidManifest
        }
        return items.compactMap { item in
            guard let fileURL = URL(string: item.file, relativeTo: baseURL) else { return nil }
            let artworkURL = item.artwork.flatMap { URL(string: $0, relativeTo: baseURL) }
            return Track(
                id: "nas:\(config.id.uuidString):\(item.id)",
                title: item.title,
                artist: item.artist,
                album: item.album ?? "",
                artworkURL: artworkURL,
                source: .nas,
                remoteURL: fileURL,
                duration: item.duration
            )
        }
    }

    func request(for track: Track, config: NASConfig) throws -> URLRequest {
        guard let url = track.remoteURL else { throw AppError.invalidURL }
        return authorizedRequest(url: url, config: config)
    }

    private func authorizedRequest(url: URL, config: NASConfig) -> URLRequest {
        var request = URLRequest(url: url)
        if !config.username.isEmpty,
           let password = SecretStore.shared.read(account: config.passwordKey),
           let credentials = "\(config.username):\(password)".data(using: .utf8) {
            request.setValue("Basic \(credentials.base64EncodedString())", forHTTPHeaderField: "Authorization")
        }
        return request
    }
}

@MainActor
final class PlayerService: ObservableObject {
    @Published private(set) var isPlaying = false
    private var player: AVPlayer?

    func playLocal(_ url: URL) {
        player = AVPlayer(url: url)
        player?.play()
        isPlaying = true
    }

    func stop() {
        player?.pause()
        player = nil
        isPlaying = false
    }
}
