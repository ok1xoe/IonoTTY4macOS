#if os(macOS)
import AppKit
import IonoTTYKit
import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        TabView {
            audio.tabItem { Label("Zvuk a PTT", systemImage: "waveform") }
            decoders.tabItem { Label("Dekodéry", systemImage: "text.alignleft") }
            messages.tabItem { Label("Zprávy", systemImage: "keyboard") }
            outputs.tabItem { Label("Logger", systemImage: "network") }
            databases.tabItem { Label("Značky", systemImage: "list.bullet") }
        }
        .frame(width: 560, height: 460)
        .onAppear { model.refreshDevices() }
    }

    private func devicePicker(_ title: String, selection: Binding<String>, devices: [String]) -> some View {
        Picker(title, selection: selection) {
            Text("Výchozí systémový").tag("")
            ForEach(devices, id: \.self) { Text($0).tag($0) }
            if !selection.wrappedValue.isEmpty, !devices.contains(selection.wrappedValue) {
                Text("\(selection.wrappedValue) (nepřipojeno)").tag(selection.wrappedValue)
            }
        }
    }

    private var audio: some View {
        Form {
            Section("Příjem") {
                devicePicker("Vstup", selection: $model.settings.inputDevice, devices: model.inputDevices)
                Picker("Kanál", selection: $model.settings.inputChannel) {
                    ForEach(InputChannel.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
            Section("Vysílání (AFSK)") {
                devicePicker("Výstup", selection: $model.settings.outputDevice, devices: model.outputDevices)
                Slider(value: $model.settings.outputLevel, in: 0.01 ... 1) {
                    Text("Úroveň \(Int(model.settings.outputLevel * 100)) %")
                }
            }
            Section("PTT") {
                Picker("Způsob", selection: $model.settings.ptt.method) {
                    ForEach(PTTMethod.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                switch model.settings.ptt.method {
                case .vox:
                    Text("Vysílač klíčuje sám podle zvuku (VOX / DATA VOX).").foregroundStyle(.secondary)
                case .serialRTS, .serialDTR:
                    devicePicker("Port", selection: $model.settings.ptt.serialPort, devices: model.serialPorts)
                case .rigctld:
                    TextField("Adresa", text: $model.settings.ptt.rigctldHost)
                    TextField("Port", value: $model.settings.ptt.rigctldPort, format: .number.grouping(.never))
                }
                Stepper("Prodleva po zaklíčování: \(model.settings.pttDelayMs) ms",
                        value: $model.settings.pttDelayMs, in: 0 ... 1000, step: 50)
            }
            Button("Obnovit seznam zařízení") { model.refreshDevices() }
        }
        .formStyle(.grouped)
    }

    private var decoders: some View {
        Form {
            TextField("Mark (Hz)", value: $model.mark, format: .number.grouping(.never))
            Toggle("Panel A: ML", isOn: $model.settings.showA)
            Toggle("Panel B: ATC + Bayes", isOn: $model.settings.showB)
            Toggle("Dekodér C: DeepRTTY", isOn: $model.settings.decoder.deepOn)
            Toggle("C: úsporný režim (zpoždění asi 4 s)", isOn: $model.settings.decoder.deepLowCPU)
            Toggle("Zobrazit spektrum a XY scope", isOn: $model.settings.showSpectrum)
            Toggle("Navrhovat značky (CALL)", isOn: $model.settings.suggest)
        }
        .formStyle(.grouped)
    }

    private var messages: some View {
        Form {
            TextField("Moje značka", text: $model.settings.myCall)
            Section("Klávesy F1–F8  ·  {MYCALL}, {CALL}") {
                ForEach(model.settings.messages.indices, id: \.self) { i in
                    HStack {
                        Text("F\(i + 1)").frame(width: 26, alignment: .leading)
                        TextField("Popis", text: $model.settings.messages[i].label).labelsHidden().frame(width: 90)
                        TextField("Text", text: $model.settings.messages[i].text).labelsHidden()
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var outputs: some View {
        Form {
            Section("Text pro logger (UDP, protokol okna pro DXLog)") {
                Toggle("Posílat", isOn: $model.settings.udpOn)
                TextField("Adresa", text: $model.settings.udpHost)
                TextField("Port", value: $model.settings.udpPort, format: .number.grouping(.never))
                Toggle("Posílat i návrhy (CALL)", isOn: $model.settings.suggestToLogger)
            }
            Section("Každý dekodér zvlášť") {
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
            database("cty.dat (kontrola prefixu)", .cty, $model.settings.databases.cty)
            database("Uživatelé ARRL LoTW", .lotw, $model.settings.databases.lotw)
            Stepper("LoTW: upload za posledních \(model.settings.databases.lotwDays) dní",
                    value: $model.settings.databases.lotwDays, in: 30 ... 3650, step: 30)
            Toggle("Call history (N1MM)", isOn: $model.settings.databases.history)
            HStack {
                Text(model.settings.databases.historyPath.isEmpty ? "soubor nevybrán"
                    : model.settings.databases.historyPath).lineLimit(1).truncationMode(.middle)
                Spacer()
                Button("Vybrat…") { chooseHistory() }
            }
            HStack {
                Text(model.databaseStatus).foregroundStyle(.secondary)
                Spacer()
                Button(model.downloading ? "Stahuji…" : "Stáhnout / aktualizovat") { model.downloadDatabases() }
                    .disabled(model.downloading)
            }
        }
        .formStyle(.grouped)
    }

    private func database(_ title: String, _ file: DatabaseFile, _ on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            Text(title)
            Text(file.modified.map { "staženo " + $0.formatted(date: .numeric, time: .omitted) } ?? "nestaženo")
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
