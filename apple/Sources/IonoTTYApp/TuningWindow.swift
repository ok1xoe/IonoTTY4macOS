#if os(macOS)
import AppKit
import SwiftUI

/// The detached spectrum window.
struct TuningWindow: View {
    static let id = "tuning"
    @Bindable var model: AppModel
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        TuningView(model: model)
            .padding(6)
            .frame(minWidth: 300, minHeight: 120)
            // The close button puts the spectrum back; at quit the choice is kept.
            .background(CloseObserver {
                if !AppDelegate.terminating { model.settings.detachedSpectrum = false }
            })
            // The system may restore the window of a last run although it is switched off now.
            .onAppear {
                if !model.settings.detachedSpectrum || !model.settings.showSpectrum { dismissWindow(id: Self.id) }
            }
    }
}

/// Opens and closes the spectrum window as the settings say. Closing the main window ends the program even when the
/// spectrum window is still open.
struct TuningWindowSwitch: ViewModifier {
    @Bindable var model: AppModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    private var wanted: Bool { model.settings.detachedSpectrum && model.settings.showSpectrum }

    func body(content: Content) -> some View {
        content
            .background(CloseObserver { if !AppDelegate.terminating { NSApp.terminate(nil) } })
            .onAppear { if wanted { openWindow(id: TuningWindow.id) } }
            .onChange(of: wanted) { _, now in
                if now { openWindow(id: TuningWindow.id) } else { dismissWindow(id: TuningWindow.id) }
            }
    }
}

/// Calls `closed` when the window of this view is closed by its close button or ⌘W.
private struct CloseObserver: NSViewRepresentable {
    let closed: () -> Void

    final class Probe: NSView {
        var closed: (() -> Void)?
        private var observer: NSObjectProtocol?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observer.map(NotificationCenter.default.removeObserver)
            observer = nil
            guard let window else { return }
            observer = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.closed?() }
            }
        }
    }

    func makeNSView(context: Context) -> Probe { Probe() }

    func updateNSView(_ view: Probe, context: Context) { view.closed = closed }
}
#endif
