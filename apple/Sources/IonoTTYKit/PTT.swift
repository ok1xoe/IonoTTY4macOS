import Foundation

public enum PTTMethod: String, CaseIterable, Sendable, Codable {
    /// The transmitter keys itself on the audio.
    case vox
    case serialRTS, serialDTR
    /// Hamlib's rigctld over TCP (CAT).
    case rigctld
}

public struct PTTConfig: Codable, Equatable, Sendable {
    public var method = PTTMethod.vox
    public var serialPort = ""
    public var rigctldHost = "127.0.0.1"
    public var rigctldPort = 4532

    public init() {}
}

public struct PTTError: Error, LocalizedError {
    public let message: String
    public var errorDescription: String? { message }
}

public protocol PTTDevice: AnyObject {
    func set(_ transmit: Bool) throws
}

final class VoxPTT: PTTDevice {
    func set(_ transmit: Bool) throws {}
}

public enum PTT {
    public static func open(_ config: PTTConfig) throws -> PTTDevice {
        switch config.method {
        case .vox:
            return VoxPTT()
        case .serialRTS, .serialDTR:
            #if os(macOS)
            return try SerialPTT(path: config.serialPort, rts: config.method == .serialRTS)
            #else
            throw PTTError(message: "This platform has no serial port")
            #endif
        case .rigctld:
            return try RigctldPTT(host: config.rigctldHost, port: config.rigctldPort)
        }
    }
}
