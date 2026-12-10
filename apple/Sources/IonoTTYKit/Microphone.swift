import AVFoundation

public enum Microphone {
    /// Asks the system once; later answers come from the privacy settings.
    public static func allowed() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .audio)
    }
}
