import IonoTTYKit
import SwiftUI

struct PaneView: View {
    @Bindable var model: AppModel
    let decoder: DecoderID

    private var title: String {
        guard decoder == .c else { return decoder.title }
        switch model.deepState {
        case .unsupportedMode: return "C: DeepRTTY umí jen 45,45 Bd / 170 Hz"
        case let .unavailable(why): return "C: DeepRTTY není k dispozici (\(why))"
        case .off, .running: return model.settings.decoder.deepLowCPU ? "C: DeepRTTY (~4 s zpoždění)"
                                                                      : "C: DeepRTTY (~1,5 s zpoždění)"
        }
    }

    private var fontSize: Double { model.settings.fontSizes[decoder.rawValue] }

    private func resize(_ step: Double) {
        model.settings.fontSizes[decoder.rawValue] = min(max(fontSize + step, 9), 36)
    }

    var body: some View {
        VStack(spacing: 2) {
            HStack {
                Text(title).font(.caption.bold()).lineLimit(1)
                Spacer()
                Button("A−") { resize(-1) }
                Button("A+") { resize(1) }
                Button("Smazat") { model.clear(decoder) }
            }
            .controlSize(.mini)
            #if os(macOS)
            ReceivedText(store: model.panes[decoder.rawValue], fontSize: fontSize) { model.pick($0, decoder: decoder) }
                .border(.gray.opacity(0.4))
            #endif
        }
    }
}

#if os(macOS)
import AppKit

private final class PickingTextView: NSTextView {
    var picked: ((String) -> Void)?

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        guard event.clickCount == 2 else { return }
        let range = selectedRange()
        guard range.length > 0, range.length <= 60 else { return }
        // A portable call (OK/DL1ABC) is one word here, though the text view splits it at the slash.
        let text = string as NSString
        let breaks = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "(),."))
        let before = text.rangeOfCharacter(from: breaks, options: .backwards,
                                           range: NSRange(location: 0, length: range.location))
        let start = before.location == NSNotFound ? 0 : NSMaxRange(before)
        let after = text.rangeOfCharacter(from: breaks, range: NSRange(location: range.location,
                                                                       length: text.length - range.location))
        let end = after.location == NSNotFound ? text.length : after.location
        if end > start { picked?(text.substring(with: NSRange(location: start, length: end - start))) }
    }
}

private struct ReceivedText: NSViewRepresentable {
    let store: PaneStore
    let fontSize: Double
    let picked: (String) -> Void

    final class Coordinator {
        var store: PaneStore?
        var fontSize = 0.0
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        let view = PickingTextView(frame: .zero)
        view.isEditable = false
        view.isRichText = false
        view.autoresizingMask = [.width]
        view.isVerticallyResizable = true
        view.textContainer?.widthTracksTextView = true
        view.textContainerInset = NSSize(width: 4, height: 4)
        scroll.documentView = view
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? PickingTextView else { return }
        view.picked = picked
        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        if context.coordinator.store !== store {
            context.coordinator.store = store
            store.append = { [weak view] runs in view.map { Self.add(runs, to: $0, font: $0.font) } }
            store.reset = { [weak view] in view?.string = "" }
            view.string = ""
            view.font = font
            context.coordinator.fontSize = fontSize
            Self.add(store.runs, to: view, font: font)
        } else if context.coordinator.fontSize != fontSize {
            context.coordinator.fontSize = fontSize
            view.textStorage?.addAttribute(.font, value: font,
                                           range: NSRange(location: 0, length: view.textStorage?.length ?? 0))
            view.font = font
        }
    }

    private static func colour(_ kind: TextKind) -> NSColor {
        switch kind {
        case .sure: .textColor
        case .fair: .systemOrange
        case .weak: .systemRed
        case .guess: .tertiaryLabelColor
        case .suggestion: .systemBlue
        case .transmitted: .systemBrown
        }
    }

    private static func add(_ runs: [TextRun], to view: NSTextView, font: NSFont?) {
        guard let storage = view.textStorage else { return }
        // Follow the new text unless the operator scrolled back to read.
        let atEnd = view.visibleRect.maxY >= view.bounds.maxY - 20
        let font = font ?? NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        storage.beginEditing()
        for run in runs {
            storage.append(NSAttributedString(string: run.text,
                                              attributes: [.font: font, .foregroundColor: colour(run.kind)]))
        }
        if storage.length > 25_000 { storage.deleteCharacters(in: NSRange(location: 0, length: storage.length - 20_000)) }
        storage.endEditing()
        if atEnd { view.scrollToEndOfDocument(nil) }
    }
}
#endif
