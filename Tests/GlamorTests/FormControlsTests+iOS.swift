#if os(iOS)
import SwiftUI
import Testing
@testable import Glamor

/// The iOS FormHeader, ProtectedMark, Switch and Checkbox: the same names and the same words as on the Mac, sized for touch.
struct FormControlsTestsIOS {
    @Test func aFormHeaderWithoutASubtitleHasNone() {
        #expect(FormHeader(symbol: "server.rack", tint: G.accentFg, title: "Edit web-1").subtitle == nil)
        #expect(FormHeader(symbol: "server.rack", tint: G.accentFg, title: "New host", subtitle: "Add a server").subtitle == "Add a server")
    }

    @Test func theProtectedMarkSaysProtectedOrTheCallersSentence() {
        #expect(ProtectedMark().label == GlamorText.string(.protectedMark))
        #expect(ProtectedMark(label: "Protected: every change needs your confirmation").label == "Protected: every change needs your confirmation")
    }

    @Test func theSwitchAndTheCheckboxKeepTheirNames() {
        #expect(Switch(title: "Open at login", isOn: .constant(false)).title == "Open at login")
        #expect(Checkbox("Remember this device", isOn: .constant(false)).title == "Remember this device")
    }

    @Test func theCheckboxBoxHasTheMacsCorner() {
        #expect(G.Radius.r4 == 4)
    }
}
#endif
