import Foundation

extension UserDefaults {
    static let preview: UserDefaults = {
        let defaults = UserDefaults(suiteName: "preview") ?? .standard
        defaults.set(true, forKey: DefaultsKey.isOnboarded)
        return defaults
    }()
}
