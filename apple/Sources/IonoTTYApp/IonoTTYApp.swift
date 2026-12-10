import IonoTTYKit
import SwiftUI
import UniformTypeIdentifiers
#if os(macOS)
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var model: AppModel?
    /// Quitting closes the windows too; that must not count as the operator closing one.
    @MainActor private(set) static var terminating = false

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Self.terminating = true
        return .terminateNow
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // `swift run` has no bundle: still a normal application with a window and a menu.
        NSApp.setActivationPolicy(.regular)
        // `--background` (screenshots, scripted checks) leaves the keyboard where it is.
        if !CommandLine.arguments.contains("--background") { NSApp.activate() }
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

    #if os(macOS)
    private var tuningScene: some Scene {
        Window("IonoTTY – spektrum", id: TuningWindow.id) {
            TuningWindow(model: model)
        }
        .defaultSize(width: 560, height: 260)
        // Opened and closed by the setting only, not from the Window menu.
        .commandsRemoved()
    }
    #endif

    private var content: some View {
        MainView(model: model)
            #if os(macOS)
            .modifier(TuningWindowSwitch(model: model))
            #endif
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
            .defaultSize(width: 370, height: 790)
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
            CommandGroup(before: .toolbar) {
                Toggle("Ovládací lišta", isOn: $model.settings.showControls).keyboardShortcut("1")
                Toggle("Vysílací lišta", isOn: $model.settings.showTransmit).keyboardShortcut("2")
                Toggle("Spektrum a XY scope", isOn: $model.settings.showSpectrum).keyboardShortcut("3")
                Toggle("Spektrum v samostatném okně", isOn: $model.settings.detachedSpectrum)
                    .keyboardShortcut("d")
                    .disabled(!model.settings.showSpectrum)
                Toggle("Vodopád", isOn: $model.settings.waterfall)
                Toggle("Automatické měřítko", isOn: $model.settings.autoScale)
                Picker("Rozsah spektra", selection: $model.settings.span) {
                    ForEach(AppModel.spans, id: \.self) { Text($0 == 0 ? "0–3000 Hz" : "\(Int($0)) Hz").tag($0) }
                }
                Divider()
            }
            CommandMenu("Dekódování") {
                Toggle("C: DeepRTTY", isOn: $model.settings.decoder.deepOn)
                Toggle("A: ML", isOn: $model.settings.showA)
                Toggle("B: ATC + Bayes", isOn: $model.settings.showB)
                Toggle("C: úsporný režim", isOn: $model.settings.decoder.deepLowCPU)
                Divider()
                Picker("Text pro logger", selection: $model.settings.loggerSource) {
                    ForEach(LoggerSource.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
            CommandMenu("Ladění") {
                Picker("Rychlost (Bd)", selection: $model.settings.decoder.baud) {
                    ForEach(AppModel.speeds, id: \.self) { Text($0.formatted()).tag($0) }
                }
                Picker("Shift (Hz)", selection: $model.shift) {
                    ForEach(AppModel.shifts, id: \.self) { Text("\(Int($0))").tag($0) }
                }
                Divider()
                Toggle("AFC", isOn: $model.settings.decoder.afc)
                Toggle("Obrácená polarita (Rev)", isOn: $model.settings.decoder.reverse)
                Toggle("UOS", isOn: $model.settings.decoder.uos)
                Toggle("Squelch", isOn: $model.settings.squelchOn)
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
        tuningScene
        Settings {
            SettingsView(model: model)
        }
        #endif
    }
}
