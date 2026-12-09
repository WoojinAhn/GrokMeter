import Foundation

enum IDEIdentity {
    static let fallbackName = "Grok Build"

    static func applicationURL(registeredURL: URL?, fileExists: (String) -> Bool) -> URL? {
        if let registeredURL { return registeredURL }
        return ["/Applications/Grok Build.app", "/Applications/Cursor.app"]
            .first(where: fileExists).map { URL(fileURLWithPath: $0) }
    }

    static func displayName(at appURL: URL?) -> String {
        let fallback = appURL?.lastPathComponent == "Cursor.app" ? "Cursor" : fallbackName
        guard let appURL, let bundle = Bundle(url: appURL) else { return fallback }
        // Localized InfoPlist.strings can rename the app while its raw plist and path stay unchanged.
        for key in ["CFBundleDisplayName", "CFBundleName"] {
            if let value = bundle.object(forInfoDictionaryKey: key) as? String {
                let name = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { return name }
            }
        }
        return fallback
    }
}
