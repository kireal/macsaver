import Foundation
import ScreenSaver

enum Scenes {
    static let all = (0..<nc_scene_count()).map(UInt32.init)

    static func text(_ index: UInt32, detail: Bool = false) -> String {
        let value = nc_scene_text(index, detail)
        return String(decoding: UnsafeBufferPointer(start: value.bytes, count: value.count), as: UTF8.self)
    }

    static let poses: [Double] = [0, 0, 0, 0, 0, 0, 3, 1, 3, 0]
}

enum Preferences {
    static let module = "com.kireal.MacSaver.ScreenSaver"
    private static let key = "Playback"
    private static let fields: [String: WritableKeyPath<NCSettings, UInt32>] = [
        "scene": \.scene, "shuffle": \.shuffle, "interval": \.interval, "brightness": \.brightness,
        "speed": \.speed, "fps": \.fps, "blackAfter": \.blackAfter,
    ]

    static func load(from store: UserDefaults? = ScreenSaverDefaults(forModuleWithName: module)) -> NCSettings {
        var settings = nc_defaults()
        let values = store?.dictionary(forKey: key)
        for (name, path) in fields {
            if let value = values?[name] as? NSNumber, let number = UInt32(exactly: value.int64Value) {
                settings[keyPath: path] = number
            }
        }
        return nc_normalize(settings)
    }

    @discardableResult
    static func save(_ settings: NCSettings, to store: UserDefaults? = ScreenSaverDefaults(forModuleWithName: module)) -> Bool {
        guard let store else { return false }
        store.set(fields.mapValues { Int(settings[keyPath: $0]) }, forKey: key)
        return store.synchronize()
    }
}
