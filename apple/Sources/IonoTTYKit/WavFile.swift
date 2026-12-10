import AVFoundation

/// A recording as mono samples at the receive rate (testing without a radio).
public enum WavFile {
    public static func load(_ url: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)
        let source = file.processingFormat
        guard let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: AVAudioFrameCount(file.length)),
              let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rxSampleRate, channels: 1,
                                         interleaved: false) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try file.read(into: input)
        // Left channel only, as decode_wav.
        guard let mono = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: source.sampleRate, channels: 1,
                                       interleaved: false),
              let left = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: input.frameLength),
              let samples = input.floatChannelData else { throw CocoaError(.fileReadCorruptFile) }
        left.frameLength = input.frameLength
        left.floatChannelData![0].update(from: samples[0], count: Int(input.frameLength))
        if source.sampleRate == rxSampleRate {
            return Array(UnsafeBufferPointer(start: left.floatChannelData![0], count: Int(left.frameLength)))
        }
        let capacity = AVAudioFrameCount(Double(input.frameLength) * rxSampleRate / source.sampleRate) + 4096
        guard let converter = AVAudioConverter(from: mono, to: target),
              let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        var supplied = false
        var error: NSError?
        converter.convert(to: output, error: &error) { _, status in
            if supplied { status.pointee = .endOfStream; return nil }
            supplied = true
            status.pointee = .haveData
            return left
        }
        if let error { throw error }
        return Array(UnsafeBufferPointer(start: output.floatChannelData![0], count: Int(output.frameLength)))
    }
}
