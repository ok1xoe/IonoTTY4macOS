#if os(macOS)
import Foundation

/// PTT on the RTS or DTR line of a serial port.
final class SerialPTT: PTTDevice {
    private let fd: Int32
    private let line: Int32

    init(path: String, rts: Bool) throws {
        let fd = Darwin.open(path, O_RDWR | O_NOCTTY | O_NONBLOCK)
        guard fd >= 0 else { throw PTTError(message: "Port \(path): \(String(cString: strerror(errno)))") }
        self.fd = fd
        line = rts ? TIOCM_RTS : TIOCM_DTR
        // Opening a port raises DTR and RTS: drop both before the transmitter notices.
        try change(TIOCM_RTS | TIOCM_DTR, on: false)
    }

    deinit {
        try? change(line, on: false)
        close(fd)
    }

    func set(_ transmit: Bool) throws { try change(line, on: transmit) }

    private func change(_ bits: Int32, on: Bool) throws {
        // TIOCMBIS / TIOCMBIC: _IOW('t', 108/107, int), not imported into Swift.
        let request: UInt = on ? 0x8004_746C : 0x8004_746B
        var bits = bits
        guard ioctl(fd, request, &bits) == 0 else {
            throw PTTError(message: "Sériový port: \(String(cString: strerror(errno)))")
        }
    }

    static func ports() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: "/dev")) ?? [])
            .filter { $0.hasPrefix("cu.") }.sorted().map { "/dev/" + $0 }
    }
}

public enum SerialPorts {
    public static func list() -> [String] { SerialPTT.ports() }
}
#endif
