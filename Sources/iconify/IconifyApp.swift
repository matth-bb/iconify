import SwiftUI

@main
struct IconifyApp: App {
    var body: some Scene {
        // One window: iconify edits one icon at a time, and the app quits when the window closes.
        Window("iconify", id: "main") {
            ContentView()
                .frame(minWidth: 860, minHeight: 520)
                .tint(Color.theme)
        }
        .defaultSize(width: 1100, height: 760)
    }
}

extension Color {
    /// The app's one theme colour: the accent and the preview canvas use it.
    static let theme = Color.indigo
}
