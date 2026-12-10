import Foundation
import IonoTTYKit

struct MessageKey: Codable, Equatable {
    var label: String
    var text: String
}

/// Everything the program remembers.
struct AppSettings: Codable, Equatable {
    var decoder = DecoderConfig()
    var inputDevice = ""
    var inputChannel = InputChannel.both
    var outputDevice = ""
    var outputLevel = 0.5
    var ptt = PTTConfig()
    var pttDelayMs = 100
    var squelchOn = false
    var squelchLevel = 300.0
    var showA = true
    var showB = true
    var showSpectrum = true
    /// The compact window of the original: the two bars are off until asked for.
    /// Spectrum and XY scope in a window of their own.
    var detachedSpectrum = false
    var showControls = false
    var showTransmit = false
    var waterfall = true
    var autoScale = true
    /// Hz around the pair; 0 = 0…3 kHz.
    var span = 700.0
    var fontSizes = [13.0, 13.0, 13.0]
    var loggerSource = LoggerSource.c
    var suggest = true
    var suggestToLogger = false
    var udpOn = true
    var udpHost = "127.0.0.1"
    var udpPort = 52060
    var paneUDPOn = [false, false, false]
    var paneUDPPorts = [52062, 52063, 52061]
    var databases = DatabaseConfig()
    var myCall = ""
    var messages = [
        MessageKey(label: "CQ", text: "CQ TEST {MYCALL} {MYCALL} CQ"),
        MessageKey(label: "Report", text: "{CALL} 599 599"),
        MessageKey(label: "TU", text: "{CALL} TU {MYCALL} CQ"),
        MessageKey(label: "My call", text: "{MYCALL} {MYCALL}"),
        MessageKey(label: "His call", text: "{CALL}"),
        MessageKey(label: "AGN", text: "AGN AGN"),
        MessageKey(label: "?", text: "{CALL}?"),
        MessageKey(label: "73", text: "{CALL} 73 DE {MYCALL} K"),
    ]

    static let key = "settings"

    static func load() -> AppSettings {
        SettingsStore.load(UserDefaults.standard.data(forKey: key), defaults: AppSettings())
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}
