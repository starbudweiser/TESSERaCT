import Foundation

/// Asks a guest which layout its keyboard has, and reads the answer into a name ``GuestKeyboard`` knows.
public enum GuestKeyboardQuery {
    public static func command(for family: GuestFamily) -> [String] {
        switch family {
        // BeOS has no agent to ask.
        case .beos, .haiku:
            []
        case .macOS:
            ["/usr/bin/defaults", "read", "com.apple.HIToolbox", "AppleCurrentKeyboardLayoutInputSourceID"]
        case .windows:
            ["powershell", "-NoProfile", "-NonInteractive", "-Command",
             "Get-ChildItem Registry::HKEY_USERS | Where-Object { $_.PSChildName -match '^S-1-5-21-[0-9-]+$' } | ForEach-Object { (Get-ItemProperty ('Registry::' + $_.Name + '\\Keyboard Layout\\Preload') -ErrorAction SilentlyContinue).'1' } | Select-Object -First 1"]
        case .linux:
            // The desktop's own choice first, then the system's. GNOME's list of the layouts used last
            // can name one that isn't set up any more: only what is also in its sources counts.
            ["/bin/sh", "-c", #"""
            layouts() { gsettings get org.gnome.desktop.input-sources "$1" 2>/dev/null | grep -o "'xkb', '[a-z+_-]*'" | cut -d "'" -f 4; }
            all=$(layouts sources)
            found=
            for recent in $(layouts mru-sources); do
                if printf '%s\n' "$all" | grep -qxF "$recent"; then found=$recent; break; fi
            done
            [ -n "$found" ] || found=$(printf '%s\n' "$all" | head -n 1)
            [ -n "$found" ] || found=$(. /etc/default/keyboard 2>/dev/null; echo "${XKBLAYOUT%%,*}")
            [ -n "$found" ] || found=$(localectl status 2>/dev/null | sed -n 's/.*X11 Layout: *\([a-z]*\).*/\1/p')
            echo "$found"
            """#]
        }
    }

    public static func layout(from output: String, family: GuestFamily) -> String? {
        let answer = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !answer.isEmpty, answer.count < 120, !answer.contains("\n") else { return nil }
        switch family {
        case .macOS:
            return "mac:\(answer)"
        case .beos, .haiku:
            return nil
        case .windows:
            let languages = ["0409": "us", "040c": "fr", "040a": "es", "0410": "it", "0407": "de", "0809": "gb"]
            return languages[String(answer.lowercased().suffix(4))].map { "windows:\($0)" }
        case .linux:
            // `fr+azerty` is how GNOME writes a layout and its variant.
            let code = String(answer.prefix { $0.isLetter })
            return code.isEmpty ? nil : "pc:\(code)"
        }
    }
}
