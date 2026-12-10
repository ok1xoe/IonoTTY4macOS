import AVFoundation
#if os(macOS)
import AudioToolbox
#endif

/// The sound output of the transmit audio: pulls mono float at 48 kHz, the engine converts to the device.
public final class AudioOutput: @unchecked Sendable {
    public static let sampleRate = 48000.0
    private let engine = AVAudioEngine()

    /// `device` empty = the system default output. A named device that is missing is an error: the transmit audio
    /// must not go to the speakers instead.
    public init(device: String, pull: @escaping @Sendable (UnsafeMutableBufferPointer<Float>) -> Void) throws {
        guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Self.sampleRate, channels: 1,
                                         interleaved: false) else { throw AudioError(message: "Output format") }
        #if os(macOS)
        if !device.isEmpty {
            guard let id = AudioDevices.id(named: device, input: false), let unit = engine.outputNode.audioUnit else {
                throw AudioError(message: "Output “\(device)” is not connected")
            }
            var value = id
            let status = AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
                                              &value, UInt32(MemoryLayout.size(ofValue: value)))
            guard status == noErr else { throw AudioError(message: "Cannot select the output (\(status))") }
        }
        #endif
        let source = AVAudioSourceNode(format: format) { _, _, frames, list -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            guard let data = buffers.first?.mData else { return noErr }
            pull(UnsafeMutableBufferPointer(start: data.assumingMemoryBound(to: Float.self), count: Int(frames)))
            return noErr
        }
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        engine.prepare()
        try engine.start()
    }

    public func stop() { engine.stop() }
}
