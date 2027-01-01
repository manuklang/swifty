import SwiftUI

@main
struct SwiftyApp: App {
    @StateObject private var session = Session()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(session)
                .preferredColorScheme(.dark)
            #if os(macOS)
                .frame(minWidth: 820, minHeight: 560)
            #endif
        }
    }
}
