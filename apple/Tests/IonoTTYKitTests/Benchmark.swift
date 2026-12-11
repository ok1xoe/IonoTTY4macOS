import CIonoTTY
import Foundation
import Testing
@testable import IonoTTYKit

/// Decodes both test sets with the application's chain and writes each decoder's text, for `tools/bench.py`.
/// Runs only with `IONOTTY_BENCH=<output directory>`.
@Test(.enabled(if: ProcessInfo.processInfo.environment["IONOTTY_BENCH"] != nil))
func benchmarkTestSets() throws {
    let output = URL(fileURLWithPath: ProcessInfo.processInfo.environment["IONOTTY_BENCH"]!)
    var root = URL(fileURLWithPath: #filePath)
    for _ in 0 ..< 4 { root.deleteLastPathComponent() }
    #expect(DeepWeights.load() == nil)

    for set in ["set1", "set2"] {
        let source = root.appendingPathComponent("WAV-test/\(set)")
        let target = output.appendingPathComponent(set)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        // The set's own callsign list stands in for MASTER.SCP (suggestions of A and B).
        try? FileManager.default.removeItem(at: target.appendingPathComponent("MASTER.SCP"))
        try FileManager.default.copyItem(at: source.appendingPathComponent("TEST.SCP"),
                                         to: target.appendingPathComponent("MASTER.SCP"))
        var databases = DatabaseConfig()
        databases.cty = false

        let manifest = try String(contentsOf: source.appendingPathComponent("manifest.csv"), encoding: .utf8)
        for line in manifest.split(whereSeparator: \.isNewline).dropFirst() {
            let field = line.split(separator: ",").map(String.init)
            let name = field[0].replacingOccurrences(of: ".wav", with: "")
            var config = DecoderConfig()
            config.baud = Double(field[2])!
            config.mark = Double(field[3])!
            config.space = Double(field[4])!
            config.reverse = field[5] == "reversed"
            config.deepOn = false
            let samples = try WavFile.load(source.appendingPathComponent(field[0]))

            try decode(samples, config: config, databases: databases, to: target, name: name)
        }
    }
}

/// One recording through the application's chain: NAME.a/b/c.txt (and .as/.bs with the suggested calls).
private func decode(_ samples: [Float], config: DecoderConfig, databases: DatabaseConfig, to target: URL,
                    name: String) throws {
    // A and B
    let engine = RTTYEngine(config: config)
    let suggester = CallSuggester()
    suggester.load(databases, directory: target)
    var text = ["", ""], annotated = ["", ""]
    var offset = 0
    let padded = samples + [Float](repeating: 0, count: Int(rxSampleRate * 2))
    while offset < padded.count {
        engine.feed(Array(padded[offset ..< min(offset + 4096, padded.count)]))
        offset += 4096
        let frame = engine.drain()
        for decoder in [DecoderID.a, .b] {
            for char in frame.chars[decoder.rawValue] {
                let c = String(UnicodeScalar(UInt8(bitPattern: char.c)))
                if let call = suggester.feed(char, decoder: decoder) {
                    annotated[decoder.rawValue] += " (\(call)) ".replacingOccurrences(of: "(", with: "")
                        .replacingOccurrences(of: ")", with: "")
                }
                text[decoder.rawValue] += c
                annotated[decoder.rawValue] += c
            }
        }
    }
    engine.shutdown()
    for (i, id) in ["a", "b"].enumerated() {
        try text[i].write(to: target.appendingPathComponent("\(name).\(id).txt"), atomically: true, encoding: .utf8)
        try annotated[i].write(to: target.appendingPathComponent("\(name).\(id)s.txt"), atomically: true,
                               encoding: .utf8)
    }

    // C: 45.45 Bd / 170 Hz only; the calls of the engine, without its thread.
    guard abs(config.baud - 45.45) < 3, abs(config.shift - 170) < 15 else { return }
    let deep = deep_new(rxSampleRate, config.mark, config.space, config.reverse ? 1 : 0, 0.5)!
    defer { deep_free(deep) }
    deep_set_window(deep, 6, 0.5)
    var window = [Float](repeating: 0, count: 12 * Int(DEEP_RATE))
    var out = Array(repeating: RttyChar(), count: 1024)
    var decoded = ""
    offset = 0
    while offset < padded.count {
        let n = min(4096, padded.count - offset)
        padded.withUnsafeBufferPointer { deep_push(deep, $0.baseAddress! + offset, Int32(n)) }
        offset += n
        var start: Int64 = 0
        var index: UInt32 = 0
        while deep_take(deep, &window, &start, &index) != 0 {
            let tokens = deep_infer(window, deep_window_len(deep), start, index)!
            let count = deep_merge(deep, start, tokens, 0, &out, 1024)
            decoded += String(decoding: out[..<Int(count)].map { UInt8(bitPattern: $0.c) }, as: UTF8.self)
            deep_tokens_free(tokens)
        }
    }
    try decoded.write(to: target.appendingPathComponent("\(name).c.txt"), atomically: true, encoding: .utf8)
}

/// Decodes every WAV in a directory at mark 2125 / space 2295, 45.45 Bd, for recordings without a manifest.
/// Runs only with `IONOTTY_DECODE=<directory>`; the texts are written next to the recordings.
@Test(.enabled(if: ProcessInfo.processInfo.environment["IONOTTY_DECODE"] != nil))
func decodeRecordings() throws {
    let directory = URL(fileURLWithPath: ProcessInfo.processInfo.environment["IONOTTY_DECODE"]!)
    #expect(DeepWeights.load() == nil)
    var databases = DatabaseConfig()
    databases.cty = false
    for file in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        where file.pathExtension.lowercased() == "wav" {
        var config = DecoderConfig()
        config.deepOn = false
        try decode(try WavFile.load(file), config: config, databases: databases, to: directory,
                   name: file.deletingPathExtension().lastPathComponent)
    }
}
