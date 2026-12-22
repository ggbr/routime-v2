import SwiftUI
import RoutimeKit

@main
struct RoutimeApp: App {
    @State private var store = RoutimeStore()

    var body: some Scene {
        WindowGroup { RoutimeRoot(store: store) }
    }
}
