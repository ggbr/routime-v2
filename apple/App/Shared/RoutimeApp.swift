import SwiftUI
import RoutimeKit

@main
struct RoutimeApp: App {
    var body: some Scene {
        WindowGroup {
            RoutimeRoot()
            #if os(macOS)
                .frame(minWidth: 760, minHeight: 520)
            #endif
        }
    }
}
