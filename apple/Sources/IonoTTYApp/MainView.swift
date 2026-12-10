import IonoTTYKit
import SwiftUI

struct MainView: View {
    @Bindable var model: AppModel

    private var title: String {
        if model.transmitting { return "IonoTTY – TRANSMITTING" }
        if let file = model.playingFile { return "IonoTTY – \(file)" }
        return "IonoTTY"
    }

    var body: some View {
        VStack(spacing: 4) {
            if model.transmitting { transmitBanner }
            if !model.missingDatabases.isEmpty { databaseBanner }
            if model.settings.showControls { ControlsBar(model: model) }
            if model.settings.showSpectrum, !model.settings.detachedSpectrum {
                TuningView(model: model)
                    .frame(minHeight: 80, idealHeight: 210, maxHeight: 210)
            }
            panes
            if model.settings.showTransmit { TransmitBar(model: model) }
            if let error = model.transmitError ?? model.inputError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(6)
        .frame(minWidth: 300, idealWidth: 370, maxWidth: .infinity, minHeight: 300, idealHeight: 760,
               maxHeight: .infinity)
        .navigationTitle(title)
    }

    private var transmitBanner: some View {
        Text("TX  ·  Esc to abort")
            .font(.caption.bold())
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(3)
            .background(.red, in: RoundedRectangle(cornerRadius: 4))
    }

    private var databaseBanner: some View {
        HStack {
            Text("Missing " + model.missingDatabases.map(\.rawValue).joined(separator: ", "))
                .lineLimit(2)
            Spacer()
            Button(model.downloading ? "Downloading…" : "Download") { model.downloadDatabases() }
                .disabled(model.downloading)
        }
        .font(.caption)
        .controlSize(.small)
        .padding(4)
        .background(.yellow.opacity(0.2), in: RoundedRectangle(cornerRadius: 4))
    }

    private var shown: [DecoderID] {
        var list: [DecoderID] = []
        if model.settings.decoder.deepOn { list.append(.c) }
        if model.settings.showA { list.append(.a) }
        if model.settings.showB { list.append(.b) }
        return list.isEmpty ? [.a] : list
    }

    /// Stacked in a narrow window, side by side in a wide one.
    private var panes: some View {
        GeometryReader { geometry in
            let layout = geometry.size.width < 700 ? AnyLayout(VStackLayout(spacing: 4))
                : AnyLayout(HStackLayout(spacing: 4))
            layout {
                ForEach(shown, id: \.self) { decoder in
                    PaneView(model: model, decoder: decoder)
                }
            }
        }
        .frame(maxHeight: .infinity)
    }
}

/// Spectrum with waterfall and the XY scope, in the main window or in their own.
struct TuningView: View {
    @Bindable var model: AppModel

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 4) {
                SpectrumView(model: model)
                    .overlay(alignment: .topLeading) { detachButton }
                XYScopeView(points: model.xy)
                    .frame(width: min(geometry.size.height, geometry.size.width * 0.35))
            }
        }
    }

    private var detachButton: some View {
        let detached = model.settings.detachedSpectrum
        return Button {
            model.settings.detachedSpectrum.toggle()
        } label: {
            Image(systemName: detached ? "pip.enter" : "pip.exit")
                .font(.system(size: 11))
                .padding(3)
                .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 3))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white.opacity(0.8))
        .padding(3)
        .help(detached ? "Attach to the decoders again (⌘D)" : "Detach into a separate window (⌘D)")
    }
}

extension PTTMethod {
    var title: String {
        switch self {
        case .vox: "VOX"
        case .serialRTS: "Serial port RTS"
        case .serialDTR: "Serial port DTR"
        case .rigctld: "CAT (rigctld)"
        }
    }
}

struct ControlsBar: View {
    @Bindable var model: AppModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            row
        }
    }

    private var row: some View {
        HStack(spacing: 10) {
            LevelMeter(level: model.level, squelch: model.settings.squelchOn ? model.settings.squelchLevel : nil,
                       open: model.squelchOpen, clipping: model.peak > 0.75)
                .frame(width: 110, height: 14)
            Text("Mark")
            TextField("Mark", value: $model.mark, format: .number.grouping(.never)).frame(width: 55).labelsHidden()
            Picker("Shift", selection: $model.shift) {
                ForEach(AppModel.shifts, id: \.self) { Text("\(Int($0))").tag($0) }
                if !AppModel.shifts.contains(model.settings.decoder.shift.rounded()) {
                    Text("\(Int(model.settings.decoder.shift.rounded()))").tag(model.settings.decoder.shift.rounded())
                }
            }
            .frame(width: 115)
            Picker("Bd", selection: $model.settings.decoder.baud) {
                ForEach(AppModel.speeds, id: \.self) { Text(AppModel.speedTitle($0)).tag($0) }
            }
            .frame(width: 100)
            Toggle("AFC", isOn: $model.settings.decoder.afc)
            Toggle("Rev", isOn: $model.settings.decoder.reverse)
            Toggle("UOS", isOn: $model.settings.decoder.uos)
            Toggle("SQ", isOn: $model.settings.squelchOn)
            if model.settings.squelchOn {
                Slider(value: $model.settings.squelchLevel, in: 0 ... 1023).frame(width: 80)
            }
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
        .help(clipping ? "The input is clipping" : "Signal level")
    }
}

struct SpectrumView: View {
    @Bindable var model: AppModel

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 1) {
                trace
                if model.settings.waterfall, let image = model.spectrum.waterfall {
                    Image(decorative: image, scale: 1).resizable().interpolation(.none)
                        .frame(height: geometry.size.height * 0.56)
                }
            }
            .background(.black)
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                model.tune(centre: model.spectrum.viewStart
                    + tap.location.x / geometry.size.width * model.spectrum.viewWidth)
            })
            .help("Click a signal to tune to it")
        }
    }

    private var trace: some View {
        Canvas { context, size in
            let spectrum = model.spectrum
            let background = Color(red: 0.07, green: 0.09, blue: 0.14)
            let blue = Color(red: 0.45, green: 0.75, blue: 1)
            func x(_ hz: Double) -> Double { (hz - spectrum.viewStart) / spectrum.viewWidth * size.width }
            func small(_ text: String, _ colour: Color) -> Text {
                Text(text).font(.system(size: 9)).foregroundStyle(colour)
            }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(background))
            let tones = [(model.settings.decoder.mark, "M"), (model.settings.decoder.space, "S")]
            // The bands the two tones occupy.
            for (hz, _) in tones {
                let half = model.settings.decoder.baud / 2
                context.fill(Path(CGRect(x: x(hz - half), y: 0, width: x(hz + half) - x(hz - half),
                                         height: size.height)), with: .color(.yellow.opacity(0.13)))
            }
            for division in 1 ..< Int(spectrum.divisions) {
                let y = size.height * Double(division) / spectrum.divisions
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.5)), with: .color(.white.opacity(0.15)))
                if division % 2 == 0 {
                    let db = Int(spectrum.divisionDB * (spectrum.divisions - Double(division)))
                    context.draw(small("\(db) dB", .gray), at: CGPoint(x: 3, y: y - 6), anchor: .leading)
                }
            }
            let step: Double = spectrum.viewWidth > 1200 ? 500 : spectrum.viewWidth > 400 ? 100 : 50
            for hz in stride(from: (spectrum.viewStart / step).rounded(.up) * step,
                             to: spectrum.viewStart + spectrum.viewWidth, by: step) {
                context.fill(Path(CGRect(x: x(hz), y: 0, width: 0.5, height: size.height)),
                             with: .color(.white.opacity(0.1)))
                context.draw(small(String(Int(hz)), .gray), at: CGPoint(x: x(hz), y: size.height - 6))
            }
            if !spectrum.trace.isEmpty {
                var line = Path()
                for (i, value) in spectrum.trace.enumerated() {
                    let point = CGPoint(
                        x: (Double(i) + 0.5) / Double(spectrum.trace.count) * size.width,
                        y: size.height * (1 - min(max((Double(value) - spectrum.low) / spectrum.range, 0), 1)))
                    if i == 0 { line.move(to: point) } else { line.addLine(to: point) }
                }
                var area = line
                area.addLine(to: CGPoint(x: size.width, y: size.height))
                area.addLine(to: CGPoint(x: 0, y: size.height))
                area.closeSubpath()
                context.fill(area, with: .color(blue.opacity(0.28)))
                context.stroke(line, with: .color(blue), lineWidth: 1)
            }
            for (hz, label) in tones {
                var marker = Path()
                marker.move(to: CGPoint(x: x(hz), y: 0))
                marker.addLine(to: CGPoint(x: x(hz), y: size.height))
                context.stroke(marker, with: .color(.yellow),
                               style: StrokeStyle(lineWidth: 1, dash: label == "S" ? [3, 3] : []))
                context.draw(small(label, .yellow), at: CGPoint(x: x(hz) + 6, y: 7))
            }
            context.draw(small("\(model.settings.autoScale ? "AGC " : "")\(Int(spectrum.divisionDB)) dB/div", .gray),
                         at: CGPoint(x: size.width - 3, y: 7), anchor: .trailing)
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
            for (label, point) in [("XY", CGPoint(x: 9, y: 7)), ("S", CGPoint(x: centre.x + 7, y: 7)),
                                   ("M", CGPoint(x: size.width - 7, y: centre.y - 8))] {
                context.draw(Text(label).font(.system(size: 9)).foregroundStyle(.green.opacity(0.7)), at: point)
            }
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
            ScrollView(.horizontal, showsIndicators: false) {
              HStack(spacing: 4) {
                ForEach(model.settings.messages.indices, id: \.self) { i in
                    Button("F\(i + 1) \(model.settings.messages[i].label)") {
                        model.transmit(model.settings.messages[i].text)
                    }
                    .help(model.settings.messages[i].text)
                }
              }
            }
            HStack(spacing: 6) {
                Button(model.transmitting ? "TX" : "RX") { model.toggleTransmit() }
                    .buttonStyle(.borderedProminent)
                    .tint(model.transmitting ? .red : .green)
                    .help("Transmit on / off (⌘T)")
                Button("Stop") { model.abortTransmit() }
                    .disabled(!model.transmitting)
                    .help("Abort at once (Esc)")
                TextField("Text to send, press Enter", text: $model.typed)
                    .focused($typing)
                    .onSubmit { model.sendTyped() }
                    .font(.system(.body, design: .monospaced))
                TextField("CALL", text: $model.pickedCall)
                    .frame(width: 90)
                    .font(.system(.body, design: .monospaced))
            }
        }
        .controlSize(.small)
        // The line to type into, not the mark field, has the cursor at the start.
        .onAppear { DispatchQueue.main.async { typing = true } }
    }
}
