#if os(macOS)
import AppKit
import IonoTTYKit
import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        TabView {
            audio.tabItem { Label("Audio & PTT", systemImage: "waveform") }
            decoders.tabItem { Label("Decoders", systemImage: "text.alignleft") }
            messages.tabItem { Label("Messages", systemImage: "keyboard") }
            outputs.tabItem { Label("Logger", systemImage: "network") }
            databases.tabItem { Label("Callsigns", systemImage: "list.bullet") }
        }
        .frame(width: 560, height: 460)
        .onAppear { model.refreshDevices() }
    }

    private func devicePicker(_ title: String, selection: Binding<String>, devices: [String]) -> some View {
        Picker(title, selection: selection) {
            Text("System default").tag("")
            ForEach(devices, id: \.self) { Text($0).tag($0) }
            if !selection.wrappedValue.isEmpty, !devices.contains(selection.wrappedValue) {
                Text("\(selection.wrappedValue) (not connected)").tag(selection.wrappedValue)
            }
        }
    }

    private var audio: some View {
        Form {
            Section("Receive") {
                devicePicker("Input", selection: $model.settings.inputDevice, devices: model.inputDevices)
                Picker("Channel", selection: $model.settings.inputChannel) {
                    ForEach(InputChannel.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
            Section("Transmit (AFSK)") {
                devicePicker("Output", selection: $model.settings.outputDevice, devices: model.outputDevices)
                Slider(value: $model.settings.outputLevel, in: 0.01 ... 1) {
                    Text("Level \(Int(model.settings.outputLevel * 100)) %")
                }
            }
            Section("PTT") {
                Picker("Method", selection: $model.settings.ptt.method) {
                    ForEach(PTTMethod.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                switch model.settings.ptt.method {
                case .vox:
                    Text("The transmitter keys itself on the audio (VOX / DATA VOX).").foregroundStyle(.secondary)
                case .serialRTS, .serialDTR:
                    devicePicker("Port", selection: $model.settings.ptt.serialPort, devices: model.serialPorts)
                case .rigctld:
                    TextField("Host", text: $model.settings.ptt.rigctldHost)
                    TextField("Port", value: $model.settings.ptt.rigctldPort, format: .number.grouping(.never))
                }
                Stepper("Delay after keying: \(model.settings.pttDelayMs) ms",
                        value: $model.settings.pttDelayMs, in: 0 ... 1000, step: 50)
            }
            Button("Refresh Device List") { model.refreshDevices() }
        }
        .formStyle(.grouped)
    }

    private var decoders: some View {
        Form {
            TextField("Mark (Hz)", value: $model.mark, format: .number.grouping(.never))
            Toggle("Panel A: ML", isOn: $model.settings.showA)
            Toggle("Panel B: ATC + Bayes", isOn: $model.settings.showB)
            Toggle("Decoder C: DeepRTTY", isOn: $model.settings.decoder.deepOn)
            Toggle("C: low CPU (about 4 s late)", isOn: $model.settings.decoder.deepLowCPU)
            Toggle("Show spectrum and XY scope", isOn: $model.settings.showSpectrum)
            Toggle("Suggest callsigns (CALL)", isOn: $model.settings.suggest)
        }
        .formStyle(.grouped)
    }

    private var messages: some View {
        Form {
            TextField("My callsign", text: $model.settings.myCall)
            Section("Keys F1–F8  ·  {MYCALL}, {CALL}") {
                ForEach(model.settings.messages.indices, id: \.self) { i in
                    HStack {
                        Text("F\(i + 1)").frame(width: 26, alignment: .leading)
                        TextField("Label", text: $model.settings.messages[i].label).labelsHidden().frame(width: 90)
                        TextField("Text", text: $model.settings.messages[i].text).labelsHidden()
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var outputs: some View {
        Form {
            Section("Text to the logger (UDP, protocol of the DXLog window)") {
                Toggle("Send", isOn: $model.settings.udpOn)
                TextField("Host", text: $model.settings.udpHost)
                TextField("Port", value: $model.settings.udpPort, format: .number.grouping(.never))
                Toggle("Send the suggestions (CALL) too", isOn: $model.settings.suggestToLogger)
            }
            Section("Each decoder separately") {
                ForEach(DecoderID.allCases, id: \.self) { decoder in
                    HStack {
                        Toggle(decoder.title, isOn: $model.settings.paneUDPOn[decoder.rawValue])
                        Spacer()
                        TextField("Port", value: $model.settings.paneUDPPorts[decoder.rawValue],
                                  format: .number.grouping(.never))
                            .labelsHidden().frame(width: 70)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var databases: some View {
        Form {
            database("MASTER.SCP", .scp, $model.settings.databases.scp)
            database("cty.dat (prefix check)", .cty, $model.settings.databases.cty)
            database("ARRL LoTW users", .lotw, $model.settings.databases.lotw)
            Stepper("LoTW: uploaded within the last \(model.settings.databases.lotwDays) days",
                    value: $model.settings.databases.lotwDays, in: 30 ... 3650, step: 30)
            Toggle("Call history (N1MM)", isOn: $model.settings.databases.history)
            HStack {
                Text(model.settings.databases.historyPath.isEmpty ? "no file chosen"
                    : model.settings.databases.historyPath).lineLimit(1).truncationMode(.middle)
                Spacer()
                Button("Choose…") { chooseHistory() }
            }
            HStack {
                Text(model.databaseStatus).foregroundStyle(.secondary)
                Spacer()
                Button(model.downloading ? "Downloading…" : "Download / Update") { model.downloadDatabases() }
                    .disabled(model.downloading)
            }
        }
        .formStyle(.grouped)
    }

    private func database(_ title: String, _ file: DatabaseFile, _ on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            Text(title)
            Text(file.modified.map { "downloaded " + $0.formatted(.dateTime.year().month().day().locale(AppInfo.locale)) } ?? "not downloaded")
        }
    }

    private func chooseHistory() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            var config = model.settings.databases
            config.historyPath = url.path
            config.history = true
            model.settings.databases = config
        }
    }
}
#endif
