import IonoTTYKit
import SwiftUI

struct MainView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 6) {
            ControlsBar(model: model)
            if !model.missingDatabases.isEmpty { databaseBanner }
            if model.settings.showSpectrum {
                HStack(spacing: 6) {
                    SpectrumView(model: model)
                    XYScopeView(points: model.xy).frame(width: 190)
                }
                .frame(height: 190)
            }
            panes
            TransmitBar(model: model)
            statusLine
        }
        .padding(8)
        .frame(minWidth: 820, minHeight: 520)
    }

    private var databaseBanner: some View {
        HStack {
            Text("Chybí databáze značek: " + model.missingDatabases.map(\.rawValue).joined(separator: ", "))
            Button(model.downloading ? "Stahuji…" : "Stáhnout") { model.downloadDatabases() }
                .disabled(model.downloading)
            Spacer()
        }
        .padding(6)
        .background(.yellow.opacity(0.2), in: RoundedRectangle(cornerRadius: 6))
    }

    private var shown: [DecoderID] {
        var list: [DecoderID] = []
        if model.settings.decoder.deepOn { list.append(.c) }
        if model.settings.showA { list.append(.a) }
        if model.settings.showB { list.append(.b) }
        return list.isEmpty ? [.a] : list
    }

    private var panes: some View {
        HStack(spacing: 6) {
            ForEach(shown, id: \.self) { decoder in
                PaneView(model: model, decoder: decoder)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var statusLine: some View {
        HStack {
            if let error = model.transmitError ?? model.inputError {
                Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
            } else if let file = model.playingFile {
                Label("Přehrávám \(file)", systemImage: "play.fill")
            } else {
                Text("Vstup: \(name(model.settings.inputDevice))  ·  Výstup: \(name(model.settings.outputDevice))  ·  PTT: \(model.settings.ptt.method.title)")
            }
            Spacer()
            Text(model.databaseStatus)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func name(_ device: String) -> String { device.isEmpty ? "výchozí systémový" : device }
}

extension PTTMethod {
    var title: String {
        switch self {
        case .vox: "VOX"
        case .serialRTS: "sériový port RTS"
        case .serialDTR: "sériový port DTR"
        case .rigctld: "CAT (rigctld)"
        }
    }
}

struct ControlsBar: View {
    @Bindable var model: AppModel

    private static let speeds = [45.45, 50.0, 75.0, 100.0]
    private static let shifts = [170.0, 200.0, 425.0, 850.0]

    private var shift: Binding<Double> {
        Binding(get: { model.settings.decoder.shift.rounded() }, set: { value in
            let sign: Double = model.settings.decoder.space >= model.settings.decoder.mark ? 1 : -1
            model.settings.decoder.space = model.settings.decoder.mark + sign * value
        })
    }

    private var mark: Binding<Double> {
        Binding(get: { model.settings.decoder.mark }, set: { value in
            guard (300 ... 2900).contains(value) else { return }
            let distance = model.settings.decoder.space - model.settings.decoder.mark
            var config = model.settings.decoder
            config.mark = value
            config.space = value + distance
            model.settings.decoder = config
        })
    }

    var body: some View {
        HStack(spacing: 10) {
            LevelMeter(level: model.level, squelch: model.settings.squelchOn ? model.settings.squelchLevel : nil,
                       open: model.squelchOpen, clipping: model.peak > 0.75)
                .frame(width: 110, height: 14)
            Text("Mark")
            TextField("Mark", value: mark, format: .number.grouping(.never)).frame(width: 55).labelsHidden()
            Picker("Shift", selection: shift) {
                ForEach(Self.shifts, id: \.self) { Text("\(Int($0))").tag($0) }
                if !Self.shifts.contains(model.settings.decoder.shift.rounded()) {
                    Text("\(Int(model.settings.decoder.shift.rounded()))").tag(model.settings.decoder.shift.rounded())
                }
            }
            .frame(width: 115)
            Picker("Bd", selection: $model.settings.decoder.baud) {
                ForEach(Self.speeds, id: \.self) { Text($0.formatted()).tag($0) }
            }
            .frame(width: 100)
            Toggle("AFC", isOn: $model.settings.decoder.afc)
            Toggle("Rev", isOn: $model.settings.decoder.reverse)
            Toggle("UOS", isOn: $model.settings.decoder.uos)
            Toggle("SQ", isOn: $model.settings.squelchOn)
            if model.settings.squelchOn {
                Slider(value: $model.settings.squelchLevel, in: 0 ... 1023).frame(width: 80)
            }
            Spacer()
            Picker("Logger", selection: $model.settings.loggerSource) {
                ForEach(LoggerSource.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .frame(width: 130)
        }
        .toggleStyle(.checkbox)
        .controlSize(.small)
    }
}

struct LevelMeter: View {
    let level: Int
    let squelch: Double?
    let open: Bool
    let clipping: Bool

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.gray.opacity(0.3)))
            let width = size.width * Double(level) / 1023
            context.fill(Path(CGRect(x: 0, y: 0, width: width, height: size.height)),
                         with: .color(clipping ? .red : open ? .green : .orange))
            if let squelch {
                let x = size.width * squelch / 1023
                context.fill(Path(CGRect(x: x - 1, y: 0, width: 2, height: size.height)), with: .color(.red))
            }
        }
        .help(clipping ? "Vstup je přebuzený" : "Úroveň signálu")
    }
}

struct SpectrumView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    trace
                    if model.settings.waterfall, let image = model.spectrum.waterfall {
                        Image(decorative: image, scale: 1).resizable().interpolation(.none)
                            .frame(height: geometry.size.height * 0.6)
                    }
                }
                .background(.black)
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in
                    model.tune(centre: model.spectrum.viewStart
                        + tap.location.x / geometry.size.width * model.spectrum.viewWidth)
                })
                .help("Kliknutím na signál naladíte")
            }
            HStack {
                Picker("Rozsah", selection: $model.settings.span) {
                    Text("0–3000 Hz").tag(0.0)
                    ForEach([1000.0, 500, 250], id: \.self) { Text("\(Int($0)) Hz").tag($0) }
                }
                .frame(width: 180)
                Toggle("Vodopád", isOn: $model.settings.waterfall)
                Toggle("Auto měřítko", isOn: $model.settings.autoScale)
                Spacer()
                Text("\(Int(model.spectrum.divisionDB)) dB/díl · mark \(Int(model.settings.decoder.mark)) / space \(Int(model.settings.decoder.space)) Hz")
                    .foregroundStyle(.secondary)
            }
            .toggleStyle(.checkbox)
            .controlSize(.mini)
            .font(.caption)
        }
    }

    private var trace: some View {
        Canvas { context, size in
            let spectrum = model.spectrum
            func x(_ hz: Double) -> Double { (hz - spectrum.viewStart) / spectrum.viewWidth * size.width }
            for division in 1 ..< Int(spectrum.divisions) {
                let y = size.height * Double(division) / spectrum.divisions
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.5)), with: .color(.white.opacity(0.15)))
            }
            if !spectrum.trace.isEmpty {
                var path = Path()
                for (i, value) in spectrum.trace.enumerated() {
                    let point = CGPoint(
                        x: (Double(i) + 0.5) / Double(spectrum.trace.count) * size.width,
                        y: size.height * (1 - min(max((Double(value) - spectrum.low) / spectrum.range, 0), 1)))
                    if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                context.stroke(path, with: .color(.green), lineWidth: 1)
            }
            for (hz, label, colour) in [(model.settings.decoder.mark, "M", Color.yellow),
                                        (model.settings.decoder.space, "S", Color.cyan)] {
                context.fill(Path(CGRect(x: x(hz) - 0.5, y: 0, width: 1, height: size.height)),
                             with: .color(colour.opacity(0.7)))
                context.draw(Text(label).font(.caption2).foregroundStyle(colour), at: CGPoint(x: x(hz) + 7, y: 8))
            }
            for hz in stride(from: (spectrum.viewStart / 100).rounded(.up) * 100,
                             to: spectrum.viewStart + spectrum.viewWidth,
                             by: spectrum.viewWidth > 1000 ? 500 : 100) {
                context.draw(Text("\(Int(hz))").font(.caption2).foregroundStyle(.gray),
                             at: CGPoint(x: x(hz), y: size.height - 7))
            }
        }
    }
}

/// X = mark filter, Y = space filter. In tune: a '+' cross.
struct XYScopeView: View {
    let points: [(x: Float, y: Float)]

    var body: some View {
        Canvas { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 6
            context.stroke(Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius,
                                                  width: 2 * radius, height: 2 * radius)),
                           with: .color(.green.opacity(0.2)))
            var axes = Path()
            axes.move(to: CGPoint(x: 2, y: centre.y))
            axes.addLine(to: CGPoint(x: size.width - 2, y: centre.y))
            axes.move(to: CGPoint(x: centre.x, y: 2))
            axes.addLine(to: CGPoint(x: centre.x, y: size.height - 2))
            context.stroke(axes, with: .color(.green.opacity(0.2)))
            var path = Path()
            for (i, point) in points.enumerated() {
                let p = CGPoint(x: centre.x + Double(point.x) * radius, y: centre.y - Double(point.y) * radius)
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            context.stroke(path, with: .color(.green), lineWidth: 0.8)
        }
        .background(.black)
        .clipped()
    }
}

struct TransmitBar: View {
    @Bindable var model: AppModel
    @FocusState private var typing: Bool

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(model.settings.messages.indices, id: \.self) { i in
                    Button("F\(i + 1) \(model.settings.messages[i].label)") {
                        model.transmit(model.settings.messages[i].text)
                    }
                    .help(model.settings.messages[i].text)
                }
                Spacer()
            }
            HStack(spacing: 6) {
                Button(model.transmitting ? "TX" : "RX") { model.toggleTransmit() }
                    .buttonStyle(.borderedProminent)
                    .tint(model.transmitting ? .red : .green)
                    .help("Zapnout / vypnout vysílání (⌘T)")
                Button("Stop") { model.abortTransmit() }
                    .disabled(!model.transmitting)
                    .help("Okamžitě přerušit (Esc)")
                TextField("Text k vysílání, Enter odešle", text: $model.typed)
                    .focused($typing)
                    .onSubmit { model.sendTyped() }
                    .font(.system(.body, design: .monospaced))
                Text("CALL")
                TextField("značka", text: $model.pickedCall)
                    .frame(width: 100)
                    .font(.system(.body, design: .monospaced))
            }
        }
        .controlSize(.small)
        // The line to type into, not the mark field, has the cursor at the start.
        .onAppear { DispatchQueue.main.async { typing = true } }
    }
}
