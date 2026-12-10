import AVFoundation
#if os(macOS)
import AudioToolbox
import CoreAudio
#endif

public enum InputChannel: Int, CaseIterable, Sendable, Codable {
    case both, left, right

    public var title: String {
        switch self {
        case .both: "L + R"
        case .left: "levý"
        case .right: "pravý"
        }
    }
}

public struct AudioError: Error, LocalizedError {
    public let message: String
    public var errorDescription: String? { message }
}

/// Resamples the device's buffers to mono float at the receive rate; keeps the resampler's state between calls.
final class RxConverter {
    private var converter: AVAudioConverter?
    private var inputFormat: AVAudioFormat?
    private let channel: InputChannel

    init(channel: InputChannel) { self.channel = channel }

    func convert(_ buffer: AVAudioPCMBuffer) -> [Float] {
        guard let source = buffer.floatChannelData, buffer.frameLength > 0,
              let mono = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: buffer.format.sampleRate,
                                       channels: 1, interleaved: false),
              let mixed = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: buffer.frameLength),
              let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rxSampleRate, channels: 1,
                                         interleaved: false) else { return [] }
        let frames = Int(buffer.frameLength)
        let channels = Int(buffer.format.channelCount)
        let stride = buffer.stride
        let left = source[0]
        // Interleaved: one pointer, the right channel one sample on; else a pointer per channel.
        let right = channels < 2 ? left : buffer.format.isInterleaved ? source[0] + 1 : source[1]
        let out = mixed.floatChannelData![0]
        for i in 0 ..< frames {
            let l = left[i * stride], r = right[i * stride]
            out[i] = channel == .left ? l : channel == .right ? r : 0.5 * (l + r)
        }
        mixed.frameLength = buffer.frameLength
        if inputFormat != mono {
            inputFormat = mono
            converter = AVAudioConverter(from: mono, to: target)
        }
        let capacity = AVAudioFrameCount(Double(frames) * rxSampleRate / mono.sampleRate) + 64
        guard let converter, let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return [] }
        var supplied = false
        var error: NSError?
        converter.convert(to: output, error: &error) { _, status in
            if supplied { status.pointee = .noDataNow; return nil }
            supplied = true
            status.pointee = .haveData
            return mixed
        }
        return Array(UnsafeBufferPointer(start: output.floatChannelData![0], count: Int(output.frameLength)))
    }
}

#if os(macOS)
/// Capture from one CoreAudio device through an input-only HAL unit. Not `AVAudioEngine`: its graph also opens the
/// output side, which fails (-10868) on a USB codec next to a different default output (seen in MCL).
public final class AudioInput: @unchecked Sendable {
    private let queue = DispatchQueue(label: "ionotty.rx", qos: .userInteractive)
    private let converter: RxConverter
    private let onSamples: @Sendable ([Float]) -> Void
    private var unit: AudioUnit?
    private var format: AVAudioFormat?

    /// `device` empty = the system default input.
    public init(device: String, channel: InputChannel, onSamples: @escaping @Sendable ([Float]) -> Void) throws {
        converter = RxConverter(channel: channel)
        self.onSamples = onSamples
        let named = device.isEmpty ? AudioDevices.defaultInput() : AudioDevices.id(named: device, input: true)
        guard let id = named else {
            throw AudioError(message: device.isEmpty ? "Žádný zvukový vstup" : "Vstup „\(device)“ není připojený")
        }
        var description = AudioComponentDescription(componentType: kAudioUnitType_Output,
                                                    componentSubType: kAudioUnitSubType_HALOutput,
                                                    componentManufacturer: kAudioUnitManufacturer_Apple,
                                                    componentFlags: 0, componentFlagsMask: 0)
        var created: AudioUnit?
        guard let component = AudioComponentFindNext(nil, &description),
              AudioComponentInstanceNew(component, &created) == noErr, let unit = created else {
            throw AudioError(message: "Nelze otevřít zvukový vstup")
        }
        self.unit = unit
        func check(_ status: OSStatus, _ what: String) throws {
            guard status == noErr else { throw AudioError(message: "Zvukový vstup: \(what) (\(status))") }
        }
        func set<T>(_ property: AudioUnitPropertyID, _ scope: AudioUnitScope, _ bus: AudioUnitElement,
                    _ value: T) throws {
            let status = withUnsafeBytes(of: value) {
                AudioUnitSetProperty(unit, property, scope, bus, $0.baseAddress, UInt32($0.count))
            }
            try check(status, "nastavení \(property)")
        }
        try set(kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Input, 1, UInt32(1))
        try set(kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Output, 0, UInt32(0))
        try set(kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, id)
        var hardware = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        try check(AudioUnitGetProperty(unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 1,
                                       &hardware, &size), "formát zařízení")
        guard hardware.mSampleRate > 0,
              let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: hardware.mSampleRate,
                                         channels: min(2, max(1, hardware.mChannelsPerFrame)), interleaved: false) else {
            throw AudioError(message: "Zvukový vstup bez formátu")
        }
        self.format = format
        try set(kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 1, format.streamDescription.pointee)
        let callback = AURenderCallbackStruct(inputProc: { refCon, flags, time, bus, frames, _ in
            Unmanaged<AudioInput>.fromOpaque(refCon).takeUnretainedValue().render(flags, time, bus, frames)
        }, inputProcRefCon: Unmanaged.passUnretained(self).toOpaque())
        try set(kAudioOutputUnitProperty_SetInputCallback, kAudioUnitScope_Global, 0, callback)
        try check(AudioUnitInitialize(unit), "inicializace")
        try check(AudioOutputUnitStart(unit), "spuštění")
    }

    deinit { stop() }

    public func stop() {
        guard let unit else { return }
        AudioOutputUnitStop(unit)
        AudioUnitUninitialize(unit)
        AudioComponentInstanceDispose(unit)
        self.unit = nil
    }

    private func render(_ flags: UnsafeMutablePointer<AudioUnitRenderActionFlags>,
                        _ time: UnsafePointer<AudioTimeStamp>, _ bus: UInt32, _ frames: UInt32) -> OSStatus {
        guard let unit, let format, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else {
            return noErr
        }
        buffer.frameLength = frames
        let status = AudioUnitRender(unit, flags, time, bus, frames, buffer.mutableAudioBufferList)
        guard status == noErr else { return status }
        let box = BufferBox(buffer)
        queue.async { [weak self] in
            guard let self else { return }
            let samples = converter.convert(box.buffer)
            if !samples.isEmpty { onSamples(samples) }
        }
        return noErr
    }
}
#else
/// Capture of the current audio session's input.
public final class AudioInput: @unchecked Sendable {
    private let engine = AVAudioEngine()

    public init(device: String, channel: InputChannel, onSamples: @escaping @Sendable ([Float]) -> Void) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement)
        try session.setActive(true)
        let converter = RxConverter(channel: channel)
        let node = engine.inputNode
        node.installTap(onBus: 0, bufferSize: 2048, format: node.outputFormat(forBus: 0)) { buffer, _ in
            let samples = converter.convert(buffer)
            if !samples.isEmpty { onSamples(samples) }
        }
        try engine.start()
    }

    public func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }
}
#endif

struct BufferBox: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer
    init(_ buffer: AVAudioPCMBuffer) { self.buffer = buffer }
}
