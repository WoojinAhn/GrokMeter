import Foundation

enum IDEIdentity {
    static let fallbackName = "Cursor"

    static func displayName(at appURL: URL?) -> String {
        guard let appURL, let bundle = Bundle(url: appURL) else { return fallbackName }
        // Localized InfoPlist.strings can rename the app while its raw plist and path stay unchanged.
        for key in ["CFBundleDisplayName", "CFBundleName"] {
            if let value = bundle.object(forInfoDictionaryKey: key) as? String {
                let name = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { return name }
            }
        }
        return fallbackName
    }
}
