import Foundation

/// `T 1` / `T 0` to a running rigctld, which owns the radio's CAT port.
final class RigctldPTT: PTTDevice {
    private let fd: Int32

    init(host: String, port: Int) throws {
        var hints = addrinfo()
        hints.ai_socktype = SOCK_STREAM
        var info: UnsafeMutablePointer<addrinfo>?
        let name = host.trimmingCharacters(in: .whitespaces)
        guard getaddrinfo(name.isEmpty ? "127.0.0.1" : name, String(port), &hints, &info) == 0, let first = info else {
            throw PTTError(message: "rigctld: unknown host \(host)")
        }
        defer { freeaddrinfo(info) }
        let fd = socket(first.pointee.ai_family, first.pointee.ai_socktype, first.pointee.ai_protocol)
        guard fd >= 0 else { throw PTTError(message: "rigctld: socket") }
        var timeout = timeval(tv_sec: 1, tv_usec: 0)
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        guard connect(fd, first.pointee.ai_addr, first.pointee.ai_addrlen) == 0 else {
            close(fd)
            throw PTTError(message: "rigctld is not running at \(host):\(port)")
        }
        self.fd = fd
    }

    deinit { close(fd) }

    func set(_ transmit: Bool) throws {
        let command = Array((transmit ? "T 1\n" : "T 0\n").utf8)
        guard command.withUnsafeBytes({ send(fd, $0.baseAddress, $0.count, 0) }) == command.count else {
            throw PTTError(message: "rigctld: connection lost")
        }
        var reply = [UInt8](repeating: 0, count: 64)
        let n = recv(fd, &reply, reply.count, 0)
        guard n > 0, String(decoding: reply[..<n], as: UTF8.self).hasPrefix("RPRT 0") else {
            throw PTTError(message: "rigctld refused PTT")
        }
    }
}
