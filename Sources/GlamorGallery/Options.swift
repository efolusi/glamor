#if os(macOS)
import AppKit
import Glamor

// Launch arguments, for scripts/check-window.sh (they change only this app, never the system settings):
//   --scene <name>            which scene the window shows (default: components; the names are in GalleryScenes);
//                             --scene=<name> works too, and any argument that starts with --scene must give a name
//   --appearance light|dark   the app's own appearance
//   --increase-contrast       draws the Increase contrast colours (IncreasedContrast.forced, debug builds only)
//   --open-sheet              opens a sheet at launch (scripts/check-window.sh reads its title as a heading)
//   --accent olive            the olive sample accent theme (light #3c4110, dark #c3c88a) instead of the copper;
//                             any other word is refused
//   --log-activations         puts the last activated control's name and a count in the window title, and prints
//                             the accessibility environment the views received
//
// SwiftUI's accessibilityReduceTransparency and colorSchemeContrast are read-only environment values, so they
// cannot be set from here, and the high-contrast NSAppearance names are not honoured for an app whose system
// setting is off: what the views received is printed, and the check script reports it.
struct Options {
    static let args = CommandLine.arguments
    static let increaseContrast = args.contains("--increase-contrast")
    static let logActivations = args.contains("--log-activations")
    static let openSheet = args.contains("--open-sheet")
    static let scene = SceneArgument.parse(args)
    static let accent: AccentTheme = AccentArgument.parse(args) ?? .copper
    static var appearance: NSAppearance.Name? {
        guard let i = args.firstIndex(of: "--appearance"), i + 1 < args.count else { return nil }
        return args[i + 1] == "dark" ? .darkAqua : .aqua
    }
}

/// `--accent <name>`: the accent theme the gallery draws with. The olive is the sample a product with its own accent uses.
enum AccentArgument {
    static let olive = AccentTheme(lightHex: "#3c4110", darkHex: "#c3c88a")!
    static let themes: [String: AccentTheme] = ["copper": .copper, "olive": olive]

    /// The theme's focus ring colour in one mode, as #RRGGBB.
    static func focusHex(_ theme: AccentTheme, dark: Bool, increased: Bool) -> String {
        let p = theme.family.focus
        let c = dark ? (increased ? p.increasedDark : p.dark) : (increased ? p.increasedLight : p.light)
        return String(format: "#%02X%02X%02X", Int((c.red * 255).rounded()), Int((c.green * 255).rounded()), Int((c.blue * 255).rounded()))
    }

    /// Nil when the flag is absent. A flag with an unknown or missing name stops the app (exit 64), so a mistyped
    /// launch never looks like a pass.
    static func parse(_ args: [String]) -> AccentTheme? {
        guard let i = args.firstIndex(of: "--accent") else { return nil }
        guard i + 1 < args.count, let theme = themes[args[i + 1]] else {
            FileHandle.standardError.write(Data("--accent needs one of: \(themes.keys.sorted().joined(separator: ", "))\n".utf8))
            exit(64)
        }
        return theme
    }
}
#endif
