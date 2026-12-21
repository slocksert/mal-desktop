import Foundation

enum L10n {
    static let bundle = Bundle.module

    static func string(_ key: String.LocalizationValue, locale: Locale) -> String {
        var resource = LocalizedStringResource(key, bundle: .atURL(bundle.bundleURL))
        resource.locale = locale
        return String(localized: resource)
    }
}
