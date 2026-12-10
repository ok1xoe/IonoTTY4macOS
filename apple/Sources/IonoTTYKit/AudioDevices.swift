#if os(macOS)
import AudioToolbox
import CoreAudio

/// CoreAudio devices by name.
public enum AudioDevices {
    public static func names(input: Bool) -> [String] { devices(input: input).map(\.name) }

    static func id(named name: String, input: Bool) -> AudioDeviceID? {
        devices(input: input).first { $0.name == name }?.id
    }

    private static func address(_ selector: AudioObjectPropertySelector,
                                _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal)
        -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    static func defaultInput() -> AudioDeviceID? {
        var a = address(kAudioHardwarePropertyDefaultInputDevice)
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &size, &id)
        return status == noErr && id != 0 ? id : nil
    }

    private static func devices(input: Bool) -> [(id: AudioDeviceID, name: String)] {
        var a = address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { id in
            var streams = address(kAudioDevicePropertyStreams,
                                  input ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeOutput)
            var length: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &length) == noErr, length > 0 else { return nil }
            var key = address(kAudioObjectPropertyName)
            var name: Unmanaged<CFString>?
            var nameSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            let status = withUnsafeMutablePointer(to: &name) {
                AudioObjectGetPropertyData(id, &key, 0, nil, &nameSize, $0)
            }
            guard status == noErr, let value = name?.takeRetainedValue() else { return nil }
            return (id, value as String)
        }
    }
}
#endif
