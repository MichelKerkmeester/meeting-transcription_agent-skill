// ───────────────────────────────────────────────────────────────
// MODULE: App Fonts
// ───────────────────────────────────────────────────────────────
import AppKit
import CoreText
import Foundation
import MuesliCore

/// Process-local, offline typography shared by SwiftUI, AppKit and text measurement.
/// Swift's static initialization registers the resources exactly once, including in tests/CLI.
enum AppFonts {
    static let family = "Inter"
    private static let cache = NSCache<NSString, NSFont>()
    private static let registration: Void = {
        let names = ["Regular", "Medium", "SemiBold", "Bold", "Italic", "BoldItalic"]
        for name in names {
            guard let url = Bundle.module.url(forResource: "Inter-\(name)", withExtension: "ttf", subdirectory: "fonts") else {
                NSLog("Muesli: missing bundled font Inter-%@", name)
                continue
            }
            var error: Unmanaged<CFError>?
            if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error), let error = error?.takeRetainedValue(),
               CFErrorGetCode(error) != CTFontManagerError.alreadyRegistered.rawValue {
                NSLog("Muesli: font registration failed: %@", String(describing: error))
            }
        }
        cache.countLimit = 128
    }()

    static func registerIfNeeded(runtime: RuntimePaths) { registerForRenderingIfNeeded() }
    static func registerForRenderingIfNeeded() { _ = registration }

    /// The face for a weight. Raycast sets text at 400 to 600 and never heavier, so anything
    /// past bold resolves to Bold rather than an extra face.
    static func postScriptName(weight: NSFont.Weight = .regular, italic: Bool = false) -> String {
        if italic { return weight >= .semibold ? "Inter-BoldItalic" : "Inter-Italic" }
        let suffix: String
        switch weight {
        case ..<NSFont.Weight.medium: suffix = "Regular"
        case ..<NSFont.Weight.semibold: suffix = "Medium"
        case ..<NSFont.Weight.bold: suffix = "SemiBold"
        default: suffix = "Bold"
        }
        return "Inter-\(suffix)"
    }

    /// Inter's default figures are proportional; tabular figures keep counters, timers and
    /// durations from shifting as their digits change.
    private static let tabularFigures: [NSFontDescriptor.FeatureKey: Int] = [
        .typeIdentifier: kNumberSpacingType,
        .selectorIdentifier: kMonospacedNumbersSelector,
    ]

    static func font(size: CGFloat, weight: NSFont.Weight = .regular, italic: Bool = false) -> NSFont {
        registerForRenderingIfNeeded()
        let name = postScriptName(weight: weight, italic: italic)
        let key = "\(name):\(size)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let font: NSFont
        if let face = NSFont(name: name, size: size) {
            let descriptor = face.fontDescriptor.addingAttributes([.featureSettings: [tabularFigures]])
            font = NSFont(descriptor: descriptor, size: size) ?? face
        } else {
            font = NSFont.systemFont(ofSize: size, weight: weight)
        }
        cache.setObject(font, forKey: key)
        return font
    }

    static func regular(_ size: CGFloat) -> NSFont { font(size: size) }
    static func medium(_ size: CGFloat) -> NSFont { font(size: size, weight: .medium) }
    static func semibold(_ size: CGFloat) -> NSFont { font(size: size, weight: .semibold) }
    static func bold(_ size: CGFloat) -> NSFont { font(size: size, weight: .bold) }
}
