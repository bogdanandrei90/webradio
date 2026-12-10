import SwiftUI

@main
struct WebRadioApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .tint(Color.radioAccent)
        }
    }
}

extension Color {
    /// The web app's accent blue, lighter in dark mode.
    static let radioAccent = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.365, green: 0.655, blue: 1.0, alpha: 1)
            : UIColor(red: 0.192, green: 0.443, blue: 0.776, alpha: 1)
    })
}
