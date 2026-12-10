import CIonoTTY
import Foundation

/// Which callsign databases are merged for the `(CALL)` suggestions.
public struct DatabaseConfig: Codable, Equatable, Sendable {
    public var scp = true
    public var cty = true
    public var lotw = false
    public var history = false
    public var lotwDays = 730
    public var historyPath = ""

    public init() {}
}

/// The downloadable databases.
public enum DatabaseFile: String, CaseIterable, Sendable {
    case scp = "MASTER.SCP"
    case cty = "cty.dat"
    case lotw = "lotw-user-activity.csv"

    public var url: URL {
        switch self {
        case .scp: URL(string: "https://www.supercheckpartial.com/MASTER.SCP")!
        case .cty: URL(string: "https://www.country-files.com/cty/cty.dat")!
        case .lotw: URL(string: "https://lotw.arrl.org/lotw-user-activity.csv")!
        }
    }

    public static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("IonoTTY", isDirectory: true)
    }

    public var local: URL { Self.directory.appendingPathComponent(rawValue) }

    public var modified: Date? {
        (try? FileManager.default.attributesOfItem(atPath: local.path))?[.modificationDate] as? Date
    }

    public func download() async throws {
        let (temporary, response) = try await URLSession.shared.download(from: url)
        defer { try? FileManager.default.removeItem(at: temporary) }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        // A captive portal or an error page must not replace a good list.
        let head = try FileHandle(forReadingFrom: temporary).read(upToCount: 64) ?? Data()
        guard !head.isEmpty, !String(decoding: head, as: UTF8.self).hasPrefix("<") else {
            throw URLError(.cannotParseResponse)
        }
        try FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
        _ = try FileManager.default.replaceItemAt(local, withItemAt: temporary)
    }
}

/// The merged list and the word matchers of decoders A and B (C has no bit likelihoods).
/// Used from one thread (the main one).
public final class CallSuggester {
    private var scp: OpaquePointer?
    private var cty: OpaquePointer?
    private var words: [OpaquePointer?] = [nil, nil]
    public private(set) var callCount = 0
    public private(set) var hasCty = false

    public init() {}

    deinit { release() }

    private func release() {
        words.forEach { $0.map { words_free($0) } }
        words = [nil, nil]
        scp.map { scp_free($0) }
        cty.map { cty_free($0) }
        scp = nil
        cty = nil
    }

    public func load(_ config: DatabaseConfig, directory: URL = DatabaseFile.directory) {
        release()
        func path(_ file: DatabaseFile) -> String { directory.appendingPathComponent(file.rawValue).path }
        let builder = scpb_new()
        if config.scp { _ = scpb_add_scp(builder, path(.scp)) }
        if config.lotw {
            if config.lotwDays > 0 {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                formatter.dateFormat = "yyyy-MM-dd"
                let since = formatter.string(from: Date(timeIntervalSinceNow: -Double(config.lotwDays) * 86400))
                _ = scpb_add_lotw(builder, path(.lotw), since)
            } else {
                _ = scpb_add_lotw(builder, path(.lotw), nil)
            }
        }
        if config.history, !config.historyPath.isEmpty { _ = scpb_add_history(builder, config.historyPath) }
        scp = scpb_finish(builder)
        if config.cty { cty = cty_load(path(.cty)) }
        callCount = scp.map { Int(scp_count($0)) } ?? 0
        hasCty = cty != nil
        // Values of win/main.c; B's ATC bits read about half as many LLR units for the same certainty.
        var a = WordsParams(max_cost: 8, margin: 6, repeat: 1, repeat_suggest: 0, max_diff: 1, min_len: 4,
                            max_char_cost: 6, weak_cost: 2, valid_margin: 2)
        var b = WordsParams(max_cost: 4, margin: 3, repeat: 1, repeat_suggest: 0, max_diff: 1, min_len: 4,
                            max_char_cost: 3, weak_cost: 1, valid_margin: 1)
        words[0] = words_new(&a, scp)
        words[1] = words_new(&b, scp)
        words.forEach { words_set_cty($0, cty) }
    }

    /// A suggestion for the word that `char` ends, if any.
    public func feed(_ char: RttyChar, decoder: DecoderID) -> String? {
        guard decoder != .c, let matcher = words[decoder.rawValue] else { return nil }
        var char = char
        var why: CChar = 0
        var out = [CChar](repeating: 0, count: 32)
        guard words_feed(matcher, &char, &out, 32, &why) != 0 else { return nil }
        return String(decoding: out.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }
}
