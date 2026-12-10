
import Foundation
import IonoTTYKit
import Observation

/// The state of the window and the glue between audio, decoders, logger output and transmitter.
@MainActor @Observable
final class AppModel {
    static let transmitLimit: TimeInterval = 180

    var settings = AppSettings.load() {
        didSet { if settings != oldValue { apply(oldValue) } }
    }
    private(set) var spectrum = SpectrumModel()
    private(set) var xy: [(x: Float, y: Float)] = []
    private(set) var level = 0
    private(set) var peak: Float = 0
    private(set) var squelchOpen = false
    private(set) var deepState = DeepState.off
    private(set) var inputError: String?
    private(set) var transmitting = false
    private(set) var transmitError: String?
    private(set) var playingFile: String?
    private(set) var databaseStatus = ""
    private(set) var downloading = false
    private(set) var inputDevices: [String] = []
    private(set) var outputDevices: [String] = []
    private(set) var serialPorts: [String] = []
    /// The call picked by a double click.
    var pickedCall = ""
    var typed = ""

    @ObservationIgnored let panes = [PaneStore(), PaneStore(), PaneStore()]
    @ObservationIgnored private let engine: RTTYEngine
    @ObservationIgnored private var input: AudioInput?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private let suggester = CallSuggester()
    @ObservationIgnored private var logger = LoggerFeed()
    @ObservationIgnored private var udp: UDPOutput?
    @ObservationIgnored private var paneUDP: [UDPOutput?] = [nil, nil, nil]
    @ObservationIgnored private let transmitter = Transmitter()
    @ObservationIgnored private var output: AudioOutput?
    @ObservationIgnored private var ptt: PTTDevice?
    @ObservationIgnored private var transmitStart = Date.distantPast
    /// Counts transmissions: a delayed step of an older one must not touch the current one.
    @ObservationIgnored private var transmission = 0
    @ObservationIgnored private var releasing = false
    /// TX was switched on by hand: idle until switched off.
    @ObservationIgnored private var held = false
    @ObservationIgnored private var playback: Task<Void, Never>?

    init() {
        engine = RTTYEngine()
        engine.configure(settings.decoder)
        engine.setZoomSpan(settings.span)
        refreshDevices()
        openUDP()
        reloadDatabases()
    }

    // MARK: - life cycle

    func start() {
        guard timer == nil else { return }
        // `--wav file.wav` plays a recording instead of the sound input, as ionotty.exe does.
        let arguments = CommandLine.arguments
        if let at = arguments.firstIndex(of: "--wav"), at + 1 < arguments.count {
            play(URL(fileURLWithPath: arguments[at + 1]))
        } else {
            startInput()
        }
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Releases PTT, whatever happens next.
    func shutdown() {
        abortTransmit()
        ptt = nil
        input?.stop()
        udp?.drain()
        settings.save()
    }

    private func apply(_ old: AppSettings) {
        settings.save()
        if settings.decoder != old.decoder {
            if transmitting { abortTransmit() }
            engine.configure(settings.decoder)
        }
        if settings.span != old.span { engine.setZoomSpan(settings.span) }
        if settings.inputDevice != old.inputDevice || settings.inputChannel != old.inputChannel { startInput() }
        if settings.ptt != old.ptt || settings.outputDevice != old.outputDevice {
            abortTransmit()
            ptt = nil
            transmitError = nil
        }
        if settings.udpOn != old.udpOn || settings.udpHost != old.udpHost || settings.udpPort != old.udpPort
            || settings.paneUDPOn != old.paneUDPOn || settings.paneUDPPorts != old.paneUDPPorts {
            openUDP()
        }
        if settings.databases != old.databases { reloadDatabases() }
    }

    func refreshDevices() {
        #if os(macOS)
        inputDevices = AudioDevices.names(input: true)
        outputDevices = AudioDevices.names(input: false)
        serialPorts = SerialPorts.list()
        #endif
    }

    // MARK: - audio

    func startInput() {
        input?.stop()
        input = nil
        inputError = nil
        guard playback == nil else { return }
        let engine = engine
        let device = settings.inputDevice
        let channel = settings.inputChannel
        Task {
            guard await Microphone.allowed() else {
                inputError = "Microphone access is not allowed (System Settings → Privacy & Security → Microphone)"
                return
            }
            // The settings may have changed while the system asked.
            guard playback == nil, device == settings.inputDevice, channel == settings.inputChannel else { return }
            input?.stop()
            do {
                input = try AudioInput(device: device, channel: channel) { engine.feed($0) }
            } catch {
                inputError = error.localizedDescription
            }
        }
    }

    /// Plays a recording into the decoders in real time instead of the sound input.
    func play(_ url: URL) {
        stopPlayback(restartInput: false)
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let samples = try WavFile.load(url)
            input?.stop()
            input = nil
            inputError = nil
            playingFile = url.lastPathComponent
            let engine = engine
            playback = Task.detached { [weak self] in
                let step = Int(rxSampleRate / 20)
                // Silence after the end lets the last characters out.
                let all = samples + [Float](repeating: 0, count: Int(rxSampleRate) * 3)
                var offset = 0
                let clock = ContinuousClock()
                var next = clock.now
                while offset < all.count, !Task.isCancelled {
                    engine.feed(Array(all[offset ..< min(offset + step, all.count)]))
                    offset += step
                    next += .milliseconds(50)
                    try? await clock.sleep(until: next)
                }
                if !Task.isCancelled { await self?.stopPlayback() }
            }
        } catch {
            inputError = "WAV: \(error.localizedDescription)"
        }
    }

    func stopPlayback(restartInput: Bool = true) {
        playback?.cancel()
        playback = nil
        playingFile = nil
        if restartInput { startInput() }
    }

    // MARK: - receive

    private func tick() {
        let frame = engine.drain()
        level = frame.level
        peak = frame.peak
        squelchOpen = frame.squelchOpen
        deepState = frame.deepState
        receive(frame.chars)
        let centre = (settings.decoder.mark + settings.decoder.space) / 2
        if settings.showSpectrum {
            var model = spectrum
            if model.update(spectrum: frame.spectrum, zoom: frame.zoom, centre: centre, span: settings.span,
                            autoScale: settings.autoScale) {
                spectrum = model
            }
            xy = scaled(frame)
        }
        tickTransmit()
    }

    private func receive(_ chars: [[RttyChar]]) {
        let now = ProcessInfo.processInfo.systemUptime
        let source = settings.loggerSource
        let live = source.live(deepRunning: deepState == .running)
        for decoder in DecoderID.allCases {
            let index = decoder.rawValue
            var received = chars[index]
            // MMTTY's SQ; not on C, whose text is seconds behind the level.
            if decoder != .c, settings.squelchOn, Double(level) < settings.squelchLevel { received = [] }
            if source.mixesC, decoder == .c { logger.addC(received.map { UInt8(bitPattern: $0.c) }, now: now) }
            let pane = panes[index]
            for char in received {
                let ascii = UInt8(bitPattern: char.c)
                if let call = suggester.feed(char, decoder: decoder), settings.suggest {
                    pane.add(" (\(call))", .suggestion)
                    if settings.suggestToLogger, decoder == live { send(Array(" (\(call))".utf8)) }
                }
                pane.character(ascii, TextKind(confidence: char.conf))
                paneUDP[index]?.text([ascii])
                if decoder == live { send(logger.live([ascii], mixing: source.mixesC, now: now)) }
            }
            pane.flush()
        }
        send(logger.flushC(mixing: source.mixesC, now: now))
    }

    private func send(_ bytes: [UInt8]) { udp?.text(bytes) }

    private func scaled(_ frame: EngineFrame) -> [(x: Float, y: Float)] {
        guard !frame.xy.isEmpty else { return [] }
        let energy = frame.xy.reduce(0) { $0 + Double($1.r) * Double($1.r) }
        let amplitude = Float((2 * energy / Double(frame.xy.count)).squareRoot()) / frame.xyReferenceGain
        xyScale = amplitude > xyScale ? amplitude : xyScale + 0.15 * (amplitude - xyScale)
        let scale = max(xyScale, 1e-6)
        return frame.xy.map { ($0.x / scale, $0.y / scale) }
    }

    @ObservationIgnored private var xyScale: Float = 1e-3

    /// The shift; changing it keeps the mark and which side of it the space is.
    var shift: Double {
        get { settings.decoder.shift.rounded() }
        set {
            let sign: Double = settings.decoder.space >= settings.decoder.mark ? 1 : -1
            settings.decoder.space = settings.decoder.mark + sign * newValue
        }
    }

    var mark: Double {
        get { settings.decoder.mark }
        set {
            guard (300 ... 2900).contains(newValue) else { return }
            var config = settings.decoder
            config.space = newValue + (config.space - config.mark)
            config.mark = newValue
            settings.decoder = config
        }
    }

    static let speeds = [45.45, 50.0, 75.0, 100.0]
    static func speedTitle(_ baud: Double) -> String { baud == baud.rounded() ? String(Int(baud)) : String(baud) }
    static let shifts = [170.0, 200.0, 425.0, 850.0]
    static let spans = [0.0, 1000, 700, 500, 250]

    /// Tunes the pair so that its centre is at `centre` Hz, keeping the shift and which tone is the mark.
    func tune(centre: Double) {
        let half = (settings.decoder.space - settings.decoder.mark) / 2
        let clamped = min(max(centre, 300), 2900)
        settings.decoder.mark = (clamped - half).rounded()
        settings.decoder.space = (clamped + half).rounded()
    }

    func clear(_ decoder: DecoderID) {
        panes[decoder.rawValue].clear()
        if decoder == settings.loggerSource.live(deepRunning: deepState == .running) { udp?.command("CLR") }
        paneUDP[decoder.rawValue]?.command("CLR")
    }

    /// A double-clicked word: a call goes into the CALL field and to the logger.
    func pick(_ word: String, decoder: DecoderID) {
        let call = word.uppercased().filter { !" ()\n,.".contains($0) }
        guard (3 ... 15).contains(call.count), call.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "/") }),
              call.contains(where: \.isNumber), call.contains(where: \.isLetter) else { return }
        pickedCall = call
        udp?.command("CALL", call)
        paneUDP[decoder.rawValue]?.command("CALL", call)
    }

    private func openUDP() {
        let hello = "IonoTTY " + AppInfo.version
        udp = settings.udpOn ? UDPOutput(host: settings.udpHost, port: settings.udpPort, hello: hello) : nil
        paneUDP = DecoderID.allCases.map { decoder in
            let i = decoder.rawValue
            return settings.paneUDPOn[i]
                ? UDPOutput(host: settings.udpHost, port: settings.paneUDPPorts[i], hello: hello) : nil
        }
    }

    // MARK: - transmit

    /// Sends the text and returns to receive; while transmitting, the text is added.
    func transmit(_ text: String) {
        let message = Macros.expand(text, myCall: settings.myCall, call: pickedCall)
        guard !message.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        if transmitting, !releasing {
            transmitter.queue(" " + message + " ")
            if !held { transmitter.finishWhenEmpty() }
            return
        }
        guard beginTransmit() else { return }
        transmitter.queue("\r\n" + message + " ")
        transmitter.finishWhenEmpty()
    }

    func sendTyped() {
        transmit(typed)
        typed = ""
    }

    /// The TX button: on = idle until switched off; off = back to receive once the text is out.
    func toggleTransmit() {
        if transmitting, !releasing {
            held = false
            transmitter.finishWhenEmpty()
        } else if beginTransmit() {
            held = true
        }
    }

    private func beginTransmit() -> Bool {
        // Cut the tail of a transmission that is just ending.
        if transmitting { endTransmit() }
        transmitError = nil
        do {
            let device = try ptt ?? PTT.open(settings.ptt)
            ptt = device
            try device.set(true)
        } catch {
            ptt = nil
            transmitError = error.localizedDescription
            return false
        }
        transmitting = true
        releasing = false
        held = false
        transmission += 1
        transmitStart = Date()
        engine.setMuted(true)
        transmitter.start(config: settings.decoder, sampleRate: AudioOutput.sampleRate, level: settings.outputLevel)
        panes[0].add("\n", .transmitted)
        let current = transmission
        Task {
            try? await Task.sleep(for: .milliseconds(max(0, settings.pttDelayMs)))
            guard current == transmission, transmitting else { return }
            do {
                let transmitter = transmitter
                output = try AudioOutput(device: settings.outputDevice) { transmitter.render($0) }
            } catch {
                transmitError = error.localizedDescription
                endTransmit()
            }
        }
        return true
    }

    private func tickTransmit() {
        let echo = transmitter.takeEcho()
        if !echo.isEmpty {
            for c in echo { panes[0].character(c, .transmitted) }
            panes[0].flush()
        }
        guard transmitting else { return }
        if Date().timeIntervalSince(transmitStart) > Self.transmitLimit {
            abortTransmit()
            transmitError = "Transmission stopped after \(Int(Self.transmitLimit)) s (safety limit)"
        } else if transmitter.isFinished, !releasing, output != nil {
            releasing = true
            let current = transmission
            // What the engine has rendered is still on its way out of the device.
            Task {
                try? await Task.sleep(for: .milliseconds(250))
                guard current == transmission, releasing else { return }
                endTransmit()
            }
        }
    }

    /// Esc: silence and receive at once.
    func abortTransmit() {
        guard transmitting else { return }
        transmitter.abort()
        endTransmit()
    }

    private func endTransmit() {
        output?.stop()
        output = nil
        do {
            try ptt?.set(false)
        } catch {
            // The transmitter must not stay keyed. Closing drops a serial line, but rigctld keeps the last state:
            // try once more on a new connection.
            ptt = nil
            do {
                ptt = try PTT.open(settings.ptt)
                try ptt?.set(false)
            } catch {
                ptt = nil
                transmitError = "PTT could not be released, check the radio: \(error.localizedDescription)"
            }
        }
        transmitting = false
        releasing = false
        held = false
        engine.setMuted(false)
        panes[0].add("\n", .transmitted)
        panes[0].flush()
    }

    // MARK: - databases

    func reloadDatabases() {
        suggester.load(settings.databases)
        databaseStatus = suggester.callCount > 0
            ? "\(suggester.callCount) calls" + (suggester.hasCty ? " + cty.dat" : "")
            : "no callsign list"
    }

    var missingDatabases: [DatabaseFile] {
        _ = databaseStatus
        return enabledDownloads.filter { $0.modified == nil }
    }

    private var enabledDownloads: [DatabaseFile] {
        let d = settings.databases
        return DatabaseFile.allCases.filter { $0 == .scp ? d.scp : $0 == .cty ? d.cty : d.lotw }
    }

    func downloadDatabases() {
        guard !downloading else { return }
        downloading = true
        let files = enabledDownloads
        Task {
            var failed: [String] = []
            for file in files {
                do { try await file.download() } catch { failed.append(file.rawValue) }
            }
            downloading = false
            reloadDatabases()
            if !failed.isEmpty { databaseStatus += " · not downloaded: " + failed.joined(separator: ", ") }
        }
    }
}

enum AppInfo {
    /// The interface is English; numbers and dates are written to match, whatever the Mac's region.
    static let locale = Locale(identifier: "en_US")

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }
}
