import Foundation
import MusicKit

enum TrackSource: String, Codable, CaseIterable, Identifiable {
    case appleMusic
    case nas

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appleMusic: return "Apple Music"
        case .nas: return "NAS"
        }
    }
}

struct Track: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let artworkURL: URL?
    let source: TrackSource
    let remoteURL: URL?
    let duration: TimeInterval?
    let appleSongID: String?

    init(
        id: String,
        title: String,
        artist: String,
        album: String,
        artworkURL: URL? = nil,
        source: TrackSource,
        remoteURL: URL? = nil,
        duration: TimeInterval? = nil,
        appleSongID: String? = nil
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.artworkURL = artworkURL
        self.source = source
        self.remoteURL = remoteURL
        self.duration = duration
        self.appleSongID = appleSongID
    }
}

extension Track {
    init(song: Song) {
        self.init(
            id: "apple:\(song.id.rawValue)",
            title: song.title,
            artist: song.artistName,
            album: song.albumTitle ?? "",
            artworkURL: song.artwork?.url(width: 800, height: 800),
            source: .appleMusic,
            duration: song.duration,
            appleSongID: song.id.rawValue
        )
    }
}

struct NASConfig: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var baseURL: String
    var username: String
    var manifestPath: String

    init(
        id: UUID = UUID(),
        name: String,
        baseURL: String,
        username: String,
        manifestPath: String = "apple-music.json"
    ) {
        self.id = id
        self.name = name
        self.baseURL = baseURL
        self.username = username
        self.manifestPath = manifestPath
    }

    var passwordKey: String { "nas-password-\(id.uuidString)" }
}

struct NASManifestItem: Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let album: String?
    let file: String
    let artwork: String?
    let duration: TimeInterval?
}

struct NASManifest: Codable {
    let tracks: [NASManifestItem]
}

struct DownloadedTrack: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let localURL: URL
    let date: Date
}

extension Track {
    var displaySource: String {
        source == .appleMusic ? "Apple Music" : "NAS"
    }
}
