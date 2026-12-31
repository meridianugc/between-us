import SwiftUI

@main
struct BetweenUsApp: App {
    @State private var store = Store()
    @State private var incoming: String?
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .fontDesign(.rounded)
                .overlay {
                    // Hides what's on screen in the app switcher.
                    if phase != .active { Color.page.overlay(Pair(near: 1, size: 96)).ignoresSafeArea() }
                }
                .onOpenURL { url in
                    guard let code = Store.code(from: url.absoluteString), code != store.token else { return }
                    if store.token == nil { open(code) } else { incoming = code }
                }
                .alert("Switch to this link?", isPresented: Binding(get: { incoming != nil }, set: { if !$0 { incoming = nil } }), presenting: incoming) { code in
                    Button("Switch") { open(code) }
                    Button("Stay as I am", role: .cancel) {}
                } message: { _ in
                    Text("You’re already signed in. This link belongs to someone else, or it’s a newer one of yours.")
                }
        }
    }

    private func open(_ code: String) {
        Task {
            do { try await store.signIn(code: code) } catch { store.problem = error.localizedDescription }
        }
    }
}

struct RootView: View {
    @Environment(Store.self) private var store
    @State private var error: String?

    var body: some View {
        Group {
            if store.token == nil {
                JoinView()
            } else if let home = store.home {
                if !home.me.joined {
                    WelcomeView()
                } else if home.me.name.isEmpty || home.partner.name.isEmpty {
                    NamesView()
                } else {
                    HomeView()
                }
            } else {
                VStack(spacing: 20) {
                    Pair(near: 0.5, busy: error == nil)
                    if let error {
                        Text(error).multilineTextAlignment(.center)
                        Button("Try again") { Task { await load() } }.buttonStyle(.main)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.page)
                .task { await load() }
            }
        }
    }

    private func load() async {
        error = nil
        do { try await store.refresh() } catch is CancellationError {} catch { self.error = error.localizedDescription }
    }
}
