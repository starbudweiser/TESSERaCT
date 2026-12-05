// Les deux réglages de base des applis (Socle) : « Police très lisible » (Atkinson Hyperlegible Next, licence OFL,
// police du système par défaut) et « Taille de l'interface » (90 à 150 %, ⌥ + ⌥ − ⌥ 0). Tailles et touches viennent
// de Socle `swift/InterfaceZoom.swift`, adapté aux fenêtres SwiftUI.
import AppKit
import CoreText
import SwiftUI

enum InterfaceStyle {
    static let legibleKey = "legibleFont"
    static let zoomKey = "interfaceZoom"
    static let family = "Atkinson Hyperlegible Next"
    static let levels: [Double] = [0.9, 1.0, 1.15, 1.3, 1.5]

    /// Police du système tant que l'autre ne peut pas être chargée (lancement hors paquet d'appli).
    static let isLegibleFontAvailable: Bool = {
        // La police du paquet de l'appli ; installée sur le Mac, elle convient aussi.
        if let url = Bundle.main.url(forResource: "AtkinsonHyperlegibleNext", withExtension: "ttf", subdirectory: "fonts") {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        return NSFontManager.shared.availableMembers(ofFontFamily: family)?.isEmpty == false
    }()

    static var usesLegibleFont: Bool { UserDefaults.standard.bool(forKey: legibleKey) && isLegibleFontAvailable }

    static var zoom: Double {
        let value = UserDefaults.standard.double(forKey: zoomKey)
        return value == 0 ? 1 : min(max(value, levels.first!), levels.last!)
    }

    static func label(_ level: Double) -> String { "\(Int((level * 100).rounded())) %" }

    /// Les tailles qui tiennent à l'écran, pour la plus grande des fenêtres de réglages ; la normale et les plus
    /// petites restent toujours proposées.
    static func available(in area: NSSize, base: NSSize = NSSize(width: 760, height: 620)) -> [Double] {
        levels.filter { $0 <= 1 || (base.width * $0 <= area.width && base.height * $0 <= area.height) }
    }

    static func next(from current: Double, step: Int, in allowed: [Double]) -> Double {
        if step == 0 { return 1 }
        return (step > 0 ? allowed.first { $0 > current + 0.001 } : allowed.last { $0 < current - 0.001 }) ?? current
    }

    static func change(by step: Int) {
        let area = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1440, height: 900)
        UserDefaults.standard.set(next(from: zoom, step: step, in: available(in: area)), forKey: zoomKey)
    }

    /// +1, −1 ou 0 d'après la touche (`plain` : sans modificateur, `shifted` : avec ⇧), quelle que soit la disposition.
    static func step(plain: String, shifted: String) -> Int? {
        if plain == "+" || plain == "=" || shifted == "+" { return 1 }
        if plain == "-" || plain == "−" { return -1 }
        if plain == "0" || shifted == "0" { return 0 }
        return nil
    }

    private static var monitor: Any?

    /// ⌥ avec + − 0, dans les fenêtres de l'appli. Pendant la saisie d'un texte, ⌥ garde son usage ; dans la fenêtre
    /// d'une machine, toutes les touches vont à la machine.
    @MainActor static func installShortcuts() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            nonisolated(unsafe) let key = event
            let handled = MainActor.assumeIsolated {
                guard key.modifierFlags.intersection([.command, .option, .control]) == .option,
                      let window = key.window, window.isZoomed(byInterface: true),
                      !(window.firstResponder is NSTextView),
                      let step = step(plain: key.characters(byApplyingModifiers: []) ?? "",
                                      shifted: key.characters(byApplyingModifiers: .shift) ?? "") else { return false }
                change(by: step)
                return true
            }
            return handled ? nil : event
        }
    }
}

/// Une police de l'appli : les mêmes écritures que `Font` (`.callout`, `.caption.weight(.semibold)`,
/// `.system(size: 12)`), rendues avec la police du système ou la police très lisible.
struct AppFont: Hashable {
    private enum Base: Hashable {
        case style(Font.TextStyle)
        case size(CGFloat)
    }

    private var base: Base
    private var weight: Font.Weight?
    private var design: Font.Design?
    private var isMonospaced = false

    static let largeTitle = AppFont(base: .style(.largeTitle))
    static let title = AppFont(base: .style(.title))
    static let title2 = AppFont(base: .style(.title2))
    static let title3 = AppFont(base: .style(.title3))
    static let headline = AppFont(base: .style(.headline))
    static let subheadline = AppFont(base: .style(.subheadline))
    static let body = AppFont(base: .style(.body))
    static let callout = AppFont(base: .style(.callout))
    static let footnote = AppFont(base: .style(.footnote))
    static let caption = AppFont(base: .style(.caption))
    static let caption2 = AppFont(base: .style(.caption2))

    static func system(size: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil) -> AppFont {
        AppFont(base: .size(size), weight: weight, design: design)
    }

    static func system(_ style: Font.TextStyle, design: Font.Design? = nil, weight: Font.Weight? = nil) -> AppFont {
        AppFont(base: .style(style), weight: weight, design: design)
    }

    func weight(_ weight: Font.Weight) -> AppFont {
        var font = self
        font.weight = weight
        return font
    }

    func bold() -> AppFont { weight(.bold) }

    func monospaced() -> AppFont {
        var font = self
        font.isMonospaced = true
        return font
    }

    func font(legible: Bool) -> Font {
        // Une écriture à chasse fixe le reste : la police très lisible n'en a pas.
        guard legible, !isMonospaced, design != .monospaced else {
            var font: Font = switch base {
            case .style(let style): .system(style, design: design, weight: weight)
            case .size(let size): .system(size: size, weight: weight, design: design)
            }
            if isMonospaced { font = font.monospaced() }
            return font
        }
        let size: CGFloat = switch base {
        case .size(let size): size
        case .style(let style): NSFont.preferredFont(forTextStyle: Self.appKit(style)).pointSize
        }
        let usual: Font.Weight = base == .style(.headline) ? .bold : .regular
        return .custom(InterfaceStyle.family, fixedSize: size).weight(weight ?? usual)
    }

    private static func appKit(_ style: Font.TextStyle) -> NSFont.TextStyle {
        switch style {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}

private struct AppFontModifier: ViewModifier {
    @AppStorage(InterfaceStyle.legibleKey) private var legible = false
    let font: AppFont

    func body(content: Content) -> some View {
        content.font(font.font(legible: legible && InterfaceStyle.isLegibleFontAvailable))
    }
}

extension View {
    func appFont(_ font: AppFont) -> some View {
        modifier(AppFontModifier(font: font))
    }

    /// La police et la taille choisies, pour tout ce qu'un écran montre. À poser une fois à la racine de chaque
    /// fenêtre, feuille ou bulle.
    func appInterface() -> some View {
        modifier(AppInterfaceModifier())
    }
}

private struct AppInterfaceModifier: ViewModifier {
    @AppStorage(InterfaceStyle.legibleKey) private var legible = false
    @AppStorage(InterfaceStyle.zoomKey) private var storedZoom = 1.0

    func body(content: Content) -> some View {
        let zoom = storedZoom == 0 ? 1 : storedZoom
        ZoomLayout(zoom: zoom) {
            content
                .environment(\.font, AppFont.body.font(legible: legible && InterfaceStyle.isLegibleFontAvailable))
                .scaleEffect(zoom, anchor: .topLeading)
        }
        .background(ZoomedWindowProbe(zoom: zoom))
    }
}

/// Le contenu est disposé à sa taille normale et occupe `zoom` fois la place : la fenêtre grandit d'un bloc, les
/// proportions ne changent pas, et les clics tombent juste.
private struct ZoomLayout: Layout {
    let zoom: CGFloat

    private func inner(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width.map { $0 / zoom }, height: proposal.height.map { $0 / zoom })
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(inner(proposal)) ?? .zero
        return CGSize(width: size.width * zoom, height: size.height * zoom)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin, anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width / zoom, height: bounds.height / zoom)
        )
    }
}

/// Fait dessiner la fenêtre à la densité de la taille choisie : sans cela, SwiftUI dessine à 100 % puis étire
/// l'image, et tout est flou. Les fenêtres des scènes SwiftUI ne se sous-classent pas : leur
/// `backingScaleFactor` est remplacé à l'exécution, et ne change que pour les fenêtres marquées ici.
private struct ZoomedWindowProbe: NSViewRepresentable {
    let zoom: CGFloat

    final class Probe: NSView {
        var zoom: CGFloat = 1 { didSet { apply() } }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }
        private func apply() {
            guard let window else { return }
            WindowDensity.set(zoom, for: window)
        }
    }

    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) { view.zoom = zoom }
}

@MainActor
private enum WindowDensity {
    private static var patched: Set<ObjectIdentifier> = []

    static func set(_ zoom: CGFloat, for window: NSWindow) {
        let known = objc_getAssociatedObject(window, &zoomAssociation) as? NSNumber
        objc_setAssociatedObject(window, &zoomAssociation, NSNumber(value: Double(zoom)), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        patch(window)
        if (known?.doubleValue ?? 1) != Double(zoom) {
            // Les vues redessinent à la nouvelle densité, comme en passant d'un écran à un autre.
            NotificationCenter.default.post(name: NSWindow.didChangeBackingPropertiesNotification, object: window)
            window.contentView?.viewDidChangeBackingProperties()
        }
    }

    private static func patch(_ window: NSWindow) {
        // `class` rend la classe d'origine même quand la fenêtre est observée (KVO).
        guard let type = window.perform(NSSelectorFromString("class"))?.takeUnretainedValue() as? AnyClass,
              patched.insert(ObjectIdentifier(type)).inserted else { return }
        let selector = #selector(getter: NSWindow.backingScaleFactor)
        guard let method = class_getInstanceMethod(type, selector) else { return }
        typealias Getter = @convention(c) (AnyObject, Selector) -> CGFloat
        let original = unsafeBitCast(method_getImplementation(method), to: Getter.self)
        let replacement: @convention(block) (AnyObject) -> CGFloat = { window in
            let zoom = (objc_getAssociatedObject(window, &zoomAssociation) as? NSNumber)?.doubleValue ?? 1
            return original(window, selector) * CGFloat(zoom)
        }
        class_replaceMethod(type, selector, imp_implementationWithBlock(replacement), method_getTypeEncoding(method))
    }
}

private nonisolated(unsafe) var zoomAssociation: UInt8 = 0

extension NSWindow {
    /// Si la fenêtre suit la taille de l'interface.
    func isZoomed(byInterface: Bool) -> Bool {
        (objc_getAssociatedObject(self, &zoomAssociation) != nil) == byInterface
    }
}
