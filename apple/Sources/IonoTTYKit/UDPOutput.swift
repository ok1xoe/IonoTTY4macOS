import Foundation
import Network

/// Datagram lines `CMD|data\n` for DXLog's "Ext RTTY decoder" window and other programs (protocol of
/// `win/dxlog.h` of the Windows original, `apple/PROTOCOL-UDP.md`). Text goes after a space or line end, 150 ms after the first waiting
/// character, or when 200 characters wait. Send only.
public final class UDPOutput: @unchecked Sendable {
    private let queue = DispatchQueue(label: "ionotty.udp")
    private let connection: NWConnection
    private var text = ""
    private var count = 0
    private var timer: DispatchWorkItem?
    /// Replaces the socket in tests.
    private let sink: (@Sendable (String) -> Void)?

    public init?(host: String, port: Int, hello: String, sink: (@Sendable (String) -> Void)? = nil) {
        guard (1025 ... 65535).contains(port), let endpoint = NWEndpoint.Port(rawValue: UInt16(port)) else { return nil }
        let name = host.trimmingCharacters(in: .whitespaces)
        connection = NWConnection(host: NWEndpoint.Host(name.isEmpty ? "127.0.0.1" : name), port: endpoint, using: .udp)
        self.sink = sink
        if sink == nil { connection.start(queue: queue) }
        queue.async { self.send("HELLO|\(hello)\n") }
    }

    deinit { connection.cancel() }

    private func send(_ message: String) {
        if let sink { sink(message); return }
        connection.send(content: Data(message.utf8), completion: .contentProcessed { _ in })
    }

    private func flush() {
        timer?.cancel()
        timer = nil
        guard !text.isEmpty else { return }
        send("TXT|\(text)\n")
        text = ""
        count = 0
    }

    public func text(_ bytes: [UInt8]) {
        guard !bytes.isEmpty else { return }
        queue.async { [self] in
            for c in bytes {
                if c == 10 {
                    text += "\\n"
                } else if c >= 32, c <= 126 {
                    text.append(Character(UnicodeScalar(c)))
                } else {
                    continue
                }
                count += 1
                if c == 10 || c == 32 || count >= 200 { flush() }
            }
            if !text.isEmpty, timer == nil {
                let item = DispatchWorkItem { [weak self] in self?.flush() }
                timer = item
                queue.asyncAfter(deadline: .now() + .milliseconds(150), execute: item)
            }
        }
    }

    public func command(_ name: String, _ data: String = "") {
        let clean = data.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
        queue.async { [self] in
            flush()
            send("\(name)|\(clean)\n")
        }
    }

    /// Waits until everything queued has been handed over (tests, quitting).
    public func drain() { queue.sync { flush() } }
}
