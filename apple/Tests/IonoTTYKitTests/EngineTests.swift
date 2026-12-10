import CIonoTTY
import Foundation
import Testing
@testable import IonoTTYKit

private let root: URL = {
    var url = URL(fileURLWithPath: #filePath)
    for _ in 0 ..< 4 { url.deleteLastPathComponent() }
    return url
}()

/// Runs audio through the engine; the text of each decoder. Decoder C has its own thread: the audio goes in at a pace
/// its windows can follow.
private func decode(_ samples: [Float], config: DecoderConfig, paced: Bool) -> [String] {
    let engine = RTTYEngine(config: config)
    defer { engine.shutdown() }
    var text = ["", "", ""]
    func collect() {
        let frame = engine.drain()
        for i in 0 ..< 3 {
            text[i] += String(decoding: frame.chars[i].map { UInt8(bitPattern: $0.c) }, as: UTF8.self)
        }
    }
    let step = Int(rxSampleRate / 2)
    var offset = 0
    let padded = samples + [Float](repeating: 0, count: paced ? Int(rxSampleRate * 4) : 0)
    while offset < padded.count {
        engine.feed(Array(padded[offset ..< min(offset + step, padded.count)]))
        offset += step
        if paced { Thread.sleep(forTimeInterval: 0.12) }
        collect()
    }
    if paced { Thread.sleep(forTimeInterval: 1) }
    collect()
    return text
}

private func words(of file: String) throws -> [String] {
    let reference = try String(contentsOf: root.appendingPathComponent(file), encoding: .utf8)
    return reference.split { $0.isWhitespace }.map(String.init).filter { $0.count >= 4 }
}

@Suite(.serialized) struct EngineTests {

    @Test func cleanRecordingDecodesOnAllThreeDecoders() throws {
        #expect(DeepWeights.load() == nil)
        let samples = try WavFile.load(root.appendingPathComponent("WAV-test/set1/01_clean_45-170.wav"))
        let text = decode(samples, config: DecoderConfig(), paced: true)
        let expected = try words(of: "WAV-test/set1/01_clean_45-170.txt")
        for (index, decoded) in text.enumerated() {
            let found = expected.filter { decoded.contains($0) }.count
            #expect(found * 10 >= expected.count * 9, "decoder \(index): \(found)/\(expected.count) \(decoded)")
        }
    }

    @Test func transmittedAudioDecodes() {
        var config = DecoderConfig()
        config.deepOn = false
        let tx = Transmitter()
        tx.start(config: config, sampleRate: rxSampleRate, level: 0.5)
        tx.queue("CQ TEST DE OK1XOE OK1XOE TEST 599 001 K")
        tx.finishWhenEmpty()
        var audio: [Float] = []
        var block = [Float](repeating: 0, count: 1024)
        while !tx.isFinished, audio.count < Int(rxSampleRate) * 30 {
            block.withUnsafeMutableBufferPointer { tx.render($0) }
            audio += block
        }
        #expect(tx.isFinished)
        #expect(String(decoding: tx.takeEcho(), as: UTF8.self) == "CQ TEST DE OK1XOE OK1XOE TEST 599 001 K")
        let silence = [Float](repeating: 0, count: Int(rxSampleRate))
        let text = decode(silence + audio + silence, config: config, paced: false)
        #expect(text[0].contains("CQ TEST DE OK1XOE OK1XOE TEST 599 001 K"), "A: \(text[0])")
        #expect(text[1].contains("OK1XOE TEST 599 001"), "B: \(text[1])")
    }

    @Test func abortGoesSilentAndFinishes() {
        let tx = Transmitter()
        tx.start(config: DecoderConfig(), sampleRate: 48000, level: 1)
        tx.queue(String(repeating: "RYRY ", count: 50))
        var block = [Float](repeating: 0, count: 48000)
        block.withUnsafeMutableBufferPointer { tx.render($0) }
        #expect(!tx.isFinished)
        tx.abort()
        block.withUnsafeMutableBufferPointer { tx.render($0) }
        block.withUnsafeMutableBufferPointer { tx.render($0) }
        #expect(tx.isFinished)
        #expect(block.allSatisfy { $0 == 0 })
    }
}

@Suite struct LoggerTests {
    private func bytes(_ s: String) -> [UInt8] { Array(s.utf8) }

    @Test func cAloneFlowsWhenTheLiveDecoderIsQuiet() {
        var feed = LoggerFeed()
        feed.addC(bytes("CQ OK1XOE"), now: 10)
        #expect(String(decoding: feed.flushC(mixing: true, now: 10), as: UTF8.self) == "CQ OK1XOE")
    }

    @Test func cWordsGoBetweenLiveWordsOnTheirOwnLine() {
        var feed = LoggerFeed()
        _ = feed.live(bytes("CQ "), mixing: true, now: 10)
        feed.addC(bytes("DL1ABC 5"), now: 10)
        #expect(String(decoding: feed.flushC(mixing: true, now: 10.1), as: UTF8.self) == "\r\nDL1ABC\r\n")
        _ = feed.live(bytes("TES"), mixing: true, now: 10.2)
        #expect(feed.flushC(mixing: true, now: 10.3).isEmpty)
    }

    @Test func cThatCannotRunIsReplacedByA() {
        #expect(LoggerSource.c.live(deepRunning: false) == .a)
        #expect(LoggerSource.bPlusC.live(deepRunning: true) == .b)
    }

    @Test func udpBatchesWordsAndKeepsOrder() {
        final class Box: @unchecked Sendable { var messages: [String] = [] }
        let box = Box()
        let udp = UDPOutput(host: "", port: 52060, hello: "IonoTTY test") { box.messages.append($0) }!
        udp.text(bytes("CQ OK1XOE\r\n"))
        udp.text(bytes("K"))
        udp.command("CALL", "OK1XOE")
        udp.drain()
        #expect(box.messages == ["HELLO|IonoTTY test\n", "TXT|CQ \n", "TXT|OK1XOE\\n\n", "TXT|K\n", "CALL|OK1XOE\n"])
        #expect(UDPOutput(host: "", port: 80, hello: "") == nil)
    }

    @Test func macros() {
        #expect(Macros.expand("{CALL} DE {mycall}", myCall: "OK1XOE", call: "DL1ABC") == "DL1ABC DE OK1XOE")
    }
}
