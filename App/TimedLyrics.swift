import Foundation

enum LyricTiming {
    static let key = "lyricLeadSeconds"
    static let defaultLead = 1.0

    static func position(_ elapsed: Double, playing: Bool, defaults: UserDefaults = .standard) -> Double {
        let lead = defaults.object(forKey: key) as? Double ?? defaultLead
        return playing ? elapsed + lead : elapsed
    }
}

struct TimedLyrics {
    struct Line {
        let time: Double
        let words: String
    }
    let lines: [Line]

    init?(_ contents: String) {
        var parsed = [Line]()
        var offset = 0.0
        for raw in contents.components(separatedBy: .newlines) {
            var rest = raw.trimmingCharacters(in: .whitespaces).drop(while: { $0 == "\u{FEFF}" })
            var times = [Double]()
            while rest.first == "[", let end = rest.firstIndex(of: "]") {
                let tag = rest[rest.index(after: rest.startIndex)..<end]
                if tag.lowercased().hasPrefix("offset:"), let ms = Double(tag.dropFirst(7)), ms.isFinite {
                    offset = ms / 1000
                } else {
                    let parts = tag.split(separator: ":", omittingEmptySubsequences: false)
                    guard parts.count == 2, let minutes = Int(parts[0]), minutes >= 0,
                          let seconds = Double(parts[1]), (0..<60).contains(seconds) else { break }
                    times.append(Double(minutes) * 60 + seconds)
                }
                rest = rest[rest.index(after: end)...]
            }
            let words = rest.trimmingCharacters(in: .whitespaces)
            parsed += times.map { Line(time: $0, words: words) }
        }
        guard parsed.contains(where: { !$0.words.isEmpty }) else { return nil }
        lines = parsed.sorted { $0.time < $1.time }.map { Line(time: $0.time - offset, words: $0.words) }
    }

    func window(at position: Double) -> (previous: String, current: String, next: String) {
        let next = lines.firstIndex { $0.time > position } ?? lines.count
        func words(_ index: Int) -> String { lines.indices.contains(index) ? lines[index].words : "" }
        return (words(next - 2), words(next - 1), words(next))
    }
}

@MainActor
final class LocalLyricLibrary {
    static let shared = LocalLyricLibrary()
    private var cachedID: String?
    private var cachedLyrics: TimedLyrics?

    private func key(_ id: String) -> String { "lrc." + id }

    func lyrics(for id: String) -> TimedLyrics? {
        if cachedID != id {
            cachedLyrics = UserDefaults.standard.string(forKey: key(id)).flatMap(TimedLyrics.init)
            if cachedLyrics == nil, let file = try? LyricLookup.file(for: id),
               let text = try? String(contentsOf: file, encoding: .utf8) {
                cachedLyrics = TimedLyrics(text)
            }
            cachedID = id
        }
        return cachedLyrics
    }

    func label(for id: String) -> String {
        if UserDefaults.standard.object(forKey: key(id)) != nil { return "Imported lyrics" }
        return lyrics(for: id) == nil ? "Original demo cues" : "Cached lyrics · LRCLIB"
    }

    func didCache(_ lyrics: TimedLyrics, for id: String) {
        cachedID = id
        cachedLyrics = lyrics
    }

    func store(_ text: String, for id: String) throws {
        guard let lyrics = TimedLyrics(text) else {
            throw NSError(domain: "CarLyrics", code: 1, userInfo: [NSLocalizedDescriptionKey: "No timestamped lyric lines were found in this file."])
        }
        UserDefaults.standard.set(text, forKey: key(id))
        cachedLyrics = lyrics
        cachedID = id
    }
}
