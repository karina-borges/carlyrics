import CryptoKit
import Foundation

enum LyricLookup {
    static func file(for id: String) throws -> URL {
        let directory = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                    appropriateFor: nil, create: true)
            .appendingPathComponent("Lyrics", isDirectory: true)
        let name = SHA256.hash(data: Data(id.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(name + ".lrc")
    }

    struct Result: Decodable { let syncedLyrics: String? }

    @MainActor
    static func load(_ track: MusicCueSource, library: LocalLyricLibrary,
                     session: URLSession = .shared) async throws -> String {
        if library.lyrics(for: track.id) != nil { return library.label(for: track.id) }
        guard let artist = track.artist, !artist.isEmpty else { return "Artist unavailable · demo cues" }
        var url = URLComponents(string: "https://lrclib.net/api/get")!
        var parameters = [URLQueryItem(name: "track_name", value: track.title),
                          URLQueryItem(name: "artist_name", value: artist),
                          URLQueryItem(name: "duration", value: String(Int(track.duration.rounded())))]
        if let album = track.album, !album.isEmpty { parameters.append(.init(name: "album_name", value: album)) }
        url.queryItems = parameters
        var request = URLRequest(url: url.url!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("CarLyrics/1.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        try Task.checkCancellation()
        let status = (response as? HTTPURLResponse)?.statusCode
        if status == 404 { return "No timed lyrics found · demo cues" }
        guard status == 200 else { throw URLError(.badServerResponse) }
        guard let text = try JSONDecoder().decode(Result.self, from: data).syncedLyrics,
              let lyrics = TimedLyrics(text) else { return "No timed lyrics found · demo cues" }
        if library.lyrics(for: track.id) == nil {
            let destination = try file(for: track.id)
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: destination, atomically: true, encoding: .utf8)
            library.didCache(lyrics, for: track.id)
        }
        return library.label(for: track.id)
    }
}
