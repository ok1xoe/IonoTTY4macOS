import IonoTTYKit
import SwiftUI
import UniformTypeIdentifiers
#if os(macOS)
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var model: AppModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // `swift run` has no bundle: still a normal application with a window and a menu.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) { model?.shutdown() }
}
#endif

@main
struct IonoTTYApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    #endif
    @State private var model = AppModel()
    @State private var choosingFile = false

    private var content: some View {
        MainView(model: model)
            .onAppear {
                #if os(macOS)
                delegate.model = model
                #endif
                model.start()
            }
            .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.wav]) { result in
                if case let .success(url) = result { model.play(url) }
            }
    }

    /// One receiver, one window on the Mac.
    private var mainScene: some Scene {
        #if os(macOS)
        Window("IonoTTY", id: "main") { content }
        #else
        WindowGroup("IonoTTY") { content }
        #endif
    }

    var body: some Scene {
        mainScene
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Přehrát WAV…") { choosingFile = true }.keyboardShortcut("o")
                Button("Zastavit přehrávání") { model.stopPlayback() }.disabled(model.playingFile == nil)
            }
            CommandMenu("Vysílání") {
                Button("TX / RX") { model.toggleTransmit() }.keyboardShortcut("t")
                Button("Přerušit vysílání") { model.abortTransmit() }.keyboardShortcut(.escape, modifiers: [])
                Divider()
                ForEach(model.settings.messages.indices, id: \.self) { i in
                    Button("F\(i + 1)  \(model.settings.messages[i].label)") {
                        model.transmit(model.settings.messages[i].text)
                    }
                    .keyboardShortcut(KeyEquivalent(Character(UnicodeScalar(0xF704 + i)!)), modifiers: [])
                }
            }
        }
        #if os(macOS)
        Settings {
            SettingsView(model: model)
        }
        #endif
    }
}
