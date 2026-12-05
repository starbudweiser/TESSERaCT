import Carbon
import Foundation

/// The keyboard layout a guest says it uses, and which keys type what with it.
///
/// A machine's keyboard only sends where a key is; which character that makes is the guest's layout.
/// ``MacKeys`` knows a US keyboard. This says the same for the layout the guest declared:
///
/// - `pc:<code>` and `windows:<code>`: a PC layout as Linux or Windows has it (`fr`, `es`, `it`, `de`,
///   `gb`, `us`);
/// - `mac:<input source>`: a Mac layout, read from this Mac's own copy of it.
public struct GuestKeyboard {
    /// What types each character: one press, or a dead key and the space that lets it out.
    private let characters: [Character: [MacKeys.Press]]

    /// Nothing for a layout that isn't known, and for `us`, which ``MacKeys`` covers.
    @MainActor
    public static func named(_ name: String?) -> GuestKeyboard? {
        guard let name, let colon = name.firstIndex(of: ":") else { return nil }
        let kind = name[..<colon], code = String(name[name.index(after: colon)...])
        switch kind {
        case "pc": return pc(code, windows: false)
        case "windows": return pc(code, windows: true)
        case "mac": return mac(code)
        default: return nil
        }
    }

    /// The presses that type `character`. `nil` when no key of this layout does.
    public func presses(typing character: Character) -> [MacKeys.Press]? {
        switch character {
        case "\n", "\r\n", "\t", " ": MacKeys.press(typing: character).map { [$0] }
        default: characters[character]
        }
    }

    // MARK: PC layouts

    /// The keys that carry characters, row by row, by their place: the Mac's number of the key in the
    /// same place. The last of the bottom row's keys on the left is the one an ISO keyboard adds.
    private static let places: [[UInt16]] = [
        [50, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24],
        [12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30, 42],
        [0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39],
        [10, 6, 7, 8, 9, 11, 45, 46, 43, 47, 44],
    ]

    /// A layout as three layers of four rows, key by key in the order of ``places``; a space is a key
    /// with nothing there.
    private struct Layout {
        var plain: [String]
        var shift: [String]
        var altGraph: [String]
        var shiftAltGraph: [String] = []
        /// Characters whose key waits for the next one before it types.
        var dead: Set<Character> = []
        /// Dead on Windows only.
        var windowsDead: Set<Character> = []
    }

    private static let layouts: [String: Layout] = [
        "fr": Layout(
            plain: ["²&é\"'(-è_çà)=", "azertyuiop^$*", "qsdfghjklmù", "<wxcvbn,;:!"],
            shift: [" 1234567890°+", "AZERTYUIOP¨£µ", "QSDFGHJKLM%", ">WXCVBN?./§"],
            altGraph: ["  ~#{[|`\\^@]}", "  €        ¤ ", "           ", "           "],
            dead: ["^", "¨"], windowsDead: ["~", "`"]),
        "es": Layout(
            plain: ["º1234567890'¡", "qwertyuiop`+ç", "asdfghjklñ´", "<zxcvbnm,.-"],
            shift: ["ª!\"·$%&/()=?¿", "QWERTYUIOP^*Ç", "ASDFGHJKLÑ¨", ">ZXCVBNM;:_"],
            altGraph: ["\\|@#~€¬      ", "  €       []}", "          {", "           "],
            dead: ["`", "´", "^", "¨"], windowsDead: ["~"]),
        "it": Layout(
            plain: ["\\1234567890'ì", "qwertyuiopè+ù", "asdfghjklòà", "<zxcvbnm,.-"],
            shift: ["|!\"£$%&/()=?^", "QWERTYUIOPé*§", "ASDFGHJKLç°", ">ZXCVBNM;:_"],
            altGraph: ["             ", "  €       [] ", "         @#", "           "],
            shiftAltGraph: ["", "          {}", "", ""]),
        "de": Layout(
            plain: ["^1234567890ß´", "qwertzuiopü+#", "asdfghjklöä", "<yxcvbnm,.-"],
            shift: ["°!\"§$%&/()=?`", "QWERTZUIOPÜ*'", "ASDFGHJKLÖÄ", ">YXCVBNM;:_"],
            altGraph: ["  ²³   {[]}\\ ", "@ €        ~ ", "           ", "|      µ   "],
            dead: ["^", "´", "`"]),
        "gb": Layout(
            plain: ["`1234567890-=", "qwertyuiop[]#", "asdfghjkl;'", "\\zxcvbnm,./"],
            shift: ["¬!\"£$%^&*()_+", "QWERTYUIOP{}~", "ASDFGHJKL:@", "|ZXCVBNM<>?"],
            altGraph: ["    €        ", "             ", "           ", "           "]),
    ]

    private static func pc(_ code: String, windows: Bool) -> GuestKeyboard? {
        guard let layout = layouts[code] else { return nil }
        let dead = windows ? layout.dead.union(layout.windowsDead) : layout.dead
        var characters: [Character: [MacKeys.Press]] = [:]
        // The plainest way to a character wins: no key held, then Shift, then AltGr.
        for (layer, modifiers) in [(layout.plain, []), (layout.shift, [MacKeys.Modifier.shift]), (layout.altGraph, [.altGraph]),
                                    (layout.shiftAltGraph, [.shift, .altGraph])] {
            for (row, keys) in zip(layer, places) {
                for (character, key) in zip(row, keys) where character != " " && characters[character] == nil {
                    var presses = [MacKeys.Press(key: key, modifiers: modifiers)]
                    if dead.contains(character) {
                        presses.append(MacKeys.Press(key: 49, modifiers: []))
                    }
                    characters[character] = presses
                }
            }
        }
        // AltGr+9 has a ^ that doesn't wait, which saves the space after the dead one.
        if code == "fr" {
            characters["^"] = [MacKeys.Press(key: 25, modifiers: [.altGraph])]
        }
        return GuestKeyboard(characters: characters)
    }

    // MARK: Mac layouts

    @MainActor
    private static func mac(_ identifier: String) -> GuestKeyboard? {
        let filter = [kTISPropertyInputSourceID as String: identifier] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource],
              let source = list.first,
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var characters: [Character: [MacKeys.Press]] = [:]
        let layers: [(UInt32, [MacKeys.Modifier])] = [
            (0, []), (UInt32(shiftKey), [.shift]), (UInt32(optionKey), [.option]), (UInt32(shiftKey | optionKey), [.shift, .option]),
        ]
        data.withUnsafeBytes { bytes in
            guard let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return }
            for (state, modifiers) in layers {
                for key in places.joined() {
                    var deadKeys: UInt32 = 0
                    var length = 0
                    var text = [UniChar](repeating: 0, count: 4)
                    var status = UCKeyTranslate(
                        layout, key, UInt16(kUCKeyActionDown), (state >> 8) & 0xff, UInt32(LMGetKbdType()), 0,
                        &deadKeys, text.count, &length, &text
                    )
                    var presses = [MacKeys.Press(key: key, modifiers: modifiers)]
                    if status == noErr, length == 0, deadKeys != 0 {
                        status = UCKeyTranslate(
                            layout, 49, UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()), 0,
                            &deadKeys, text.count, &length, &text
                        )
                        presses.append(MacKeys.Press(key: 49, modifiers: []))
                    }
                    guard status == noErr, length == 1, let scalar = Unicode.Scalar(text[0]), scalar.value > 32 else { continue }
                    let character = Character(scalar)
                    if characters[character] == nil {
                        characters[character] = presses
                    }
                }
            }
        }
        return characters.isEmpty ? nil : GuestKeyboard(characters: characters)
    }
}

extension MacKeys {
    /// The presses that type `text` on a guest that uses `layout`, or a US keyboard without one.
    /// Returns the first character no key types instead, where there is one.
    @MainActor
    public static func presses(typing text: String, layout: String?) -> Result<[Press], NotTyped> {
        let keyboard = GuestKeyboard.named(layout)
        var all: [Press] = []
        for character in text {
            guard let presses = keyboard.map({ $0.presses(typing: character) }) ?? press(typing: character).map({ [$0] }) else {
                return .failure(NotTyped(character: character))
            }
            all += presses
        }
        return .success(all)
    }

    /// Reads a press as it is written, for a guest that uses `layout`: the letter of a shortcut is the
    /// key that has it there.
    @MainActor
    public static func press(for text: String, layout: String?) throws -> Press {
        var result = try press(for: text)
        guard let keyboard = GuestKeyboard.named(layout), let last = text.split(separator: "+").last, last.count == 1,
              let character = last.lowercased().first, let found = keyboard.presses(typing: character)?.first else { return result }
        result.key = found.key
        for modifier in found.modifiers where !result.modifiers.contains(modifier) {
            result.modifiers.append(modifier)
        }
        return result
    }

    public struct NotTyped: Error, Sendable, Equatable {
        public var character: Character
    }
}
