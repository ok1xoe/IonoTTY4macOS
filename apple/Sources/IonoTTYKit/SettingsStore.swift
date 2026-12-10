import Foundation

/// Reads stored settings over the defaults, so that a setting added by a newer version does not reset the others.
public enum SettingsStore {
    public static func load<T: Codable>(_ data: Data?, defaults: T) -> T {
        guard let data, let stored = try? JSONSerialization.jsonObject(with: data),
              let base = try? JSONEncoder().encode(defaults),
              let template = try? JSONSerialization.jsonObject(with: base),
              let merged = try? JSONSerialization.data(withJSONObject: merge(template, stored)),
              let value = try? JSONDecoder().decode(T.self, from: merged) else { return defaults }
        return value
    }

    private static func merge(_ base: Any, _ over: Any) -> Any {
        guard var result = base as? [String: Any], let over = over as? [String: Any] else { return over }
        for (key, value) in over { result[key] = result[key].map { merge($0, value) } ?? value }
        return result
    }
}
