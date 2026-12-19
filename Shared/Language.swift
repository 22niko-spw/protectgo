import Foundation

/// The app speaks French or English. Both texts sit side by side in the code, so that none can be forgotten.
enum Language {
    case french, english

    /// Follows macOS, including a language chosen for this app only in System Settings. Changed by the tests.
    static var current = preferred(Locale.preferredLanguages)

    /// The first language of the user that the app speaks, otherwise English.
    static func preferred(_ languages: [String]) -> Language {
        for language in languages {
            if language.hasPrefix("fr") { return .french }
            if language.hasPrefix("en") { return .english }
        }
        return .english
    }
}

func tr(_ french: String, _ english: String) -> String { Language.current == .french ? french : english }
