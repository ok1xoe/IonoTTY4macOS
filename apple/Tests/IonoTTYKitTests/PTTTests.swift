import Foundation
import Testing
@testable import IonoTTYKit

/// A one-connection stand-in for rigctld on a free local port.
private final class FakeRigctld: @unchecked Sendable {
    let port: Int
    private let listener: Int32
    private let lock = NSLock()
    private var lines = ""

    var received: String { lock.withLock { lines } }

    init(reply: String = "RPRT 0\n") throws {
        let listener = socket(AF_INET, SOCK_STREAM, 0)
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        var size = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(listener, $0, size) == 0 && listen(listener, 1) == 0 && getsockname(listener, $0, &size) == 0
            }
        }
        try #require(bound)
        self.listener = listener
        port = Int(UInt16(bigEndian: address.sin_port))
        Thread.detachNewThread { [self] in
            let client = accept(listener, nil, nil)
            var buffer = [UInt8](repeating: 0, count: 64)
            while true {
                let n = recv(client, &buffer, buffer.count, 0)
                guard n > 0 else { break }
                lock.withLock { lines += String(decoding: buffer[..<n], as: UTF8.self) }
                _ = reply.withCString { send(client, $0, strlen($0), 0) }
            }
            close(client)
        }
    }

    deinit { close(listener) }
}

private func config(_ port: Int) -> PTTConfig {
    var config = PTTConfig()
    config.method = .rigctld
    config.rigctldPort = port
    return config
}

@Suite struct PTTTests {
    @Test func rigctldIsKeyedAndReleased() throws {
        let server = try FakeRigctld()
        let ptt = try PTT.open(config(server.port))
        try ptt.set(true)
        try ptt.set(false)
        #expect(server.received == "T 1\nT 0\n")
    }

    @Test func aRefusedKeyingIsAnError() throws {
        let server = try FakeRigctld(reply: "RPRT -11\n")
        let ptt = try PTT.open(config(server.port))
        #expect(throws: PTTError.self) { try ptt.set(true) }
    }

    @Test func noRigctldIsAnError() {
        #expect(throws: PTTError.self) { try PTT.open(config(1)) }
    }

    @Test func storedSettingsKeepNewDefaults() {
        struct Stored: Codable, Equatable { var a = 1; var inner = DatabaseConfig() }
        let old = Data(#"{"inner":{"lotw":true}}"#.utf8)
        let loaded = SettingsStore.load(old, defaults: Stored())
        #expect(loaded.a == 1)
        #expect(loaded.inner.lotw && loaded.inner.scp && loaded.inner.lotwDays == 730)
        #expect(SettingsStore.load(Data("x".utf8), defaults: Stored()) == Stored())
    }
}
