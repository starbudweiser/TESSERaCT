import GuestChannel
import Testing
@testable import VMCore

@MainActor
@Suite struct GuestKeyboardTests {
    /// Everything printable in ASCII has to be typed, and no two characters by the same presses.
    @Test func everyPCLayoutTypesASCII() throws {
        let ascii = (33...126).map { Character(UnicodeScalar($0)!) }
        // What a layout has no key for.
        let missing: [String: Set<Character>] = ["fr": [], "es": [], "it": ["`", "~"], "de": [], "gb": [], ]
        for (code, absent) in missing {
            let keyboard = try #require(GuestKeyboard.named("pc:\(code)"))
            var seen: [[MacKeys.Press]: Character] = [:]
            for character in ascii where !absent.contains(character) {
                let presses = try #require(keyboard.presses(typing: character), "\(code) has no “\(character)”")
                #expect(seen[presses] == nil, "\(code): “\(character)” and “\(seen[presses] ?? " ")”")
                seen[presses] = character
            }
        }
    }

    @Test func frenchLettersAreWhereAZERTYHasThem() throws {
        let presses = try MacKeys.presses(typing: "am", layout: "pc:fr").get()
        #expect(presses.map(\.key) == [12, 41])
        // The letter of a shortcut is the key that has it.
        #expect(try MacKeys.press(for: "ctrl+a", layout: "pc:fr").key == 12)
        #expect(try MacKeys.press(for: "ctrl+a", layout: nil).key == 0)
    }

    @Test func readsWhatEachSystemSays() {
        #expect(GuestKeyboardQuery.layout(from: "fr+azerty\n", family: .linux) == "pc:fr")
        #expect(GuestKeyboardQuery.layout(from: "0000040c\r\n", family: .windows) == "windows:fr")
        #expect(GuestKeyboardQuery.layout(from: "com.apple.keylayout.French\n", family: .macOS) == "mac:com.apple.keylayout.French")
        #expect(GuestKeyboardQuery.layout(from: "", family: .linux) == nil)
    }

    @Test func readsAMacLayout() throws {
        let keyboard = try #require(GuestKeyboard.named("mac:com.apple.keylayout.French"))
        #expect(keyboard.presses(typing: "a")?.first?.key == 12)
        #expect(keyboard.presses(typing: "@") != nil)
    }
}
