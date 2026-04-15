import SwiftUI

@main
struct Clipboard4MacApp: App {
    var body: some Scene {
        MenuBarExtra("Clipboard4Mac", systemImage: "clipboard") {
            Text("Hello")
        }
        .menuBarExtraStyle(.window)
    }
}
