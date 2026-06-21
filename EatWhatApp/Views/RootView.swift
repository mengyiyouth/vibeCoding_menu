import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            NavigationStack {
                HomeView()
            }
            .tabItem {
                Label("首页", systemImage: "house.fill")
            }

            NavigationStack {
                DishLibraryView()
            }
            .tabItem {
                Label("菜品库", systemImage: "fork.knife")
            }

            NavigationStack {
                CalendarHubView()
            }
            .tabItem {
                Label("菜单", systemImage: "calendar")
            }

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("设置", systemImage: "gearshape.fill")
            }
        }
        .onAppear {
            store.startAutoSync()
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                store.startAutoSync()
            case .background:
                store.stopAutoSync()
            case .inactive:
                break
            @unknown default:
                break
            }
        }
    }
}
