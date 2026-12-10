import CIonoTTY
import Foundation

/// The weights of decoder C (`third_party/drtty/deeprtty.bin`), loaded once and kept for the process.
public enum DeepWeights {

    private static let lock = NSLock()
    nonisolated(unsafe) private static var result: String??

    /// Where to look: the app bundle's resources, else (tests, `swift run`) the source tree.
    static func url() -> URL? {
        if let bundled = Bundle.main.url(forResource: "deeprtty", withExtension: "bin") { return bundled }
        var source = URL(fileURLWithPath: #filePath)
        for _ in 0 ..< 4 { source.deleteLastPathComponent() }
        let file = source.appendingPathComponent("third_party/drtty/deeprtty.bin")
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }

    /// `nil` = the network is ready, else why not.
    public static func load() -> String? {
        lock.withLock {
            if let result { return result }
            var error: String?
            if let url = url(), let data = try? Data(contentsOf: url), !data.isEmpty {
                // The network keeps pointers into the blob: never freed.
                let blob = UnsafeMutableRawPointer.allocate(byteCount: data.count, alignment: 64)
                data.withUnsafeBytes { blob.copyMemory(from: $0.baseAddress!, byteCount: data.count) }
                ionotty_drtty_set_weights(blob, data.count)
                error = deep_net_error().map { String(cString: $0) }
            } else {
                error = "deeprtty.bin is missing"
            }
            result = .some(error)
            return error
        }
    }
}
