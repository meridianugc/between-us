import SwiftUI

struct HomeView: View {
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase
    @State private var writing = false
    @State private var settings = false
    @State private var error: String?

    var body: some View {
        @Bindable var store = store
        NavigationStack(path: $store.path) {
            Page {
                Pair(near: 1, size: 104)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(store.me.name) and \(store.partner.name)").font(.largeTitle.bold())
                    Text("Each write your side. See what the other one meant.").foregroundStyle(Color.soft)
                }
                Button("Write about something") { writing = true }.buttonStyle(.main)
                ErrorText(message: error)
                if !store.partner.joined { InvitePanel() }
                VStack(spacing: 10) {
                    ForEach(store.home?.moments ?? []) { m in
                        NavigationLink(value: m.id) { MomentRow(moment: m, slot: store.me.slot) }.buttonStyle(.plain)
                    }
                }
            }
            .refreshable { await load() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") { settings = true }
                }
            }
            .navigationDestination(for: String.self) { MomentView(id: $0) }
        }
        .sheet(isPresented: $writing) {
            NavigationStack {
                WriteView(moment: nil) { m in
                    writing = false
                    store.path = [m.id]
                }
                .navigationTitle("Your side")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { writing = false } } }
            }
            .fontDesign(.rounded)
        }
        .sheet(isPresented: $settings) { SettingsView().fontDesign(.rounded) }
        .task(id: "\(phase == .active)\(store.path.isEmpty)") {
            // Keeps the list current while it's on screen.
            while phase == .active, store.path.isEmpty, !Task.isCancelled {
                await load()
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }

    private func load() async {
        do {
            try await store.refresh()
            error = nil
        } catch is CancellationError {} catch let e as URLError where e.code == .cancelled {} catch { self.error = error.localizedDescription }
    }
}

private struct MomentRow: View {
    var moment: Moment
    var slot: Int

    var body: some View {
        HStack(spacing: 14) {
            Pair(moment: moment, slot: slot, size: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(moment.title).font(.headline)
                Text(moment.status)
                    .font(.subheadline.weight(moment.yourTurn ? .semibold : .regular))
                    .foregroundStyle(moment.yourTurn ? Color.ink : Color.soft)
                Text(moment.day).font(.footnote).foregroundStyle(Color.soft)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.soft).accessibilityHidden(true)
        }
        .padding(16)
        .background(Color.surface, in: .rect(cornerRadius: 18))
        .contentShape(.rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}

private struct InvitePanel: View {
    @Environment(Store.self) private var store
    @State private var link: URL?
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Passage("\(store.partner.name) isn’t here yet", "Make a private link and text it to them. Making another one turns off the last.")
            if let link {
                ShareLink("Send it to \(store.partner.name)", item: link).buttonStyle(.main)
                Text("Don’t open it yourself. It signs whoever opens it in as \(store.partner.name).").font(.subheadline).foregroundStyle(Color.soft)
            } else {
                Button(busy ? "Making the link…" : "Make \(store.partner.name)’s link") {
                    Task {
                        busy = true
                        do { link = API.link(for: try await store.run { try await $0.invitePartner() }) } catch { self.error = error.localizedDescription }
                        busy = false
                    }
                }
                .buttonStyle(.quiet)
                .disabled(busy)
            }
            ErrorText(message: error)
        }
        .panel()
    }
}
