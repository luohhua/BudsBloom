import SwiftUI

// Shared by the menu bar app and WidgetKit. Use dark ink on the light blue fill.
extension Color {
    static let tianyiBlue = Color(.sRGB, red: 102.0 / 255, green: 204.0 / 255, blue: 1)
    static let onTianyiBlue = Color(.sRGB, red: 0.04, green: 0.16, blue: 0.23)
}

extension View {
    func bloomTint() -> some View {
        self.accentColor(.tianyiBlue).tint(.tianyiBlue)
    }
}
