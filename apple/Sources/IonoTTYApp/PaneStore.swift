import Foundation

/// How a piece of received text is coloured.
enum TextKind: Equatable {
    case sure, fair, weak, guess, suggestion, transmitted

    init(confidence: UInt8) {
        switch confidence {
        case 150...: self = .sure
        case 70...: self = .fair
        case 25...: self = .weak
        default: self = .guess
        }
    }
}

struct TextRun: Equatable {
    var text: String
    var kind: TextKind
}

/// The text of one pane. The view appends what is new; the store keeps it so a re-created view has it again.
@MainActor
final class PaneStore {
    private static let limit = 20_000
    private(set) var runs: [TextRun] = []
    private var length = 0
    private var pending: [TextRun] = []
    private var lastCR = false

    var append: (([TextRun]) -> Void)?
    var reset: (() -> Void)?

    /// A received character; CR, LF and CR LF all end the line once.
    func character(_ ascii: UInt8, _ kind: TextKind) {
        switch ascii {
        case 13:
            lastCR = true
            add("\n", kind)
        case 10:
            if !lastCR { add("\n", kind) }
            lastCR = false
        case 32 ..< 127:
            lastCR = false
            add(String(UnicodeScalar(ascii)), kind)
        default:
            break
        }
    }

    func add(_ text: String, _ kind: TextKind) {
        if pending.last?.kind == kind {
            pending[pending.count - 1].text += text
        } else {
            pending.append(TextRun(text: text, kind: kind))
        }
    }

    func flush() {
        guard !pending.isEmpty else { return }
        runs += pending
        length += pending.reduce(0) { $0 + $1.text.count }
        while length > Self.limit, !runs.isEmpty { length -= runs.removeFirst().text.count }
        append?(pending)
        pending = []
    }

    func clear() {
        runs = []
        pending = []
        length = 0
        reset?()
    }
}
