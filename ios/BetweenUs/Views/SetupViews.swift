import SwiftUI

struct JoinView: View {
    @Environment(Store.self) private var store
    @State private var text = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        Page {
            Pair(near: 0, on: [false, false]).padding(.top, 40)
            Text("Open your private link").font(.largeTitle.bold())
            Text("Between Us is for two people. Tap the link you were sent, or paste it here.").foregroundStyle(Color.soft)
            Field(label: "Your link or code", text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            ErrorText(message: error ?? store.problem)
            Button(busy ? "Opening…" : "Open") {
                guard let code = Store.code(from: text) else {
                    error = "That doesn’t look like a Between Us link."
                    return
                }
                Task {
                    busy = true
                    error = nil
                    do { try await store.signIn(code: code) } catch { self.error = error.localizedDescription }
                    busy = false
                }
            }
            .buttonStyle(.main)
            .disabled(busy || text.isEmpty)
        }
    }
}

struct WelcomeView: View {
    @Environment(Store.self) private var store
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        Page {
            Pair(near: 0.5).padding(.top, 24)
            Text("Hi \(store.me.name). \(store.partner.name) made this for the two of you.").font(.largeTitle.bold())
            VStack(alignment: .leading, spacing: 14) {
                Text("When something goes sideways, you each write your side, as messy as you like.")
                Text("The app turns yours into a short card. You fix anything that’s off, then share it.")
                Text("Once you’ve both shared, you each see what the other one meant and needed.")
            }
            Passage("What stays private", "\(store.partner.name) only sees the card you approve. Your card can borrow a phrase or two of yours, so change anything you’d rather not share. What you typed is stored scrambled. An AI reads it to write your card, through a provider that agrees not to keep it.")
                .panel()
            ErrorText(message: error)
            Button("I’m \(store.me.name), let me in") {
                Task {
                    busy = true
                    do {
                        try await store.run { try await $0.join() }
                        try await store.refresh()
                    } catch { self.error = error.localizedDescription }
                    busy = false
                }
            }
            .buttonStyle(.main)
            .disabled(busy)
            Button("I’m not \(store.me.name)") { store.signOut() }
                .font(.subheadline)
                .foregroundStyle(Color.soft)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
    }
}

struct NamesView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var me = ""
    @State private var partner = ""
    @State private var error: String?
    @State private var busy = false
    var embedded = false

    var body: some View {
        if embedded { form } else {
            Page {
                Pair(near: 0.5).padding(.top, 40)
                Text("Who’s this for?").font(.largeTitle.bold())
                form
            }
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 20) {
            Field(label: "Your first name", text: $me).textContentType(.givenName)
            if !store.partner.joined { Field(label: "Your partner’s first name", text: $partner) }
            ErrorText(message: error)
            Button(busy ? "Saving…" : "Save") {
                Task {
                    busy = true
                    error = nil
                    do {
                        try await store.run { try await $0.saveNames(me: me, partner: partner) }
                        try await store.refresh()
                        if embedded { dismiss() }
                    } catch { self.error = error.localizedDescription }
                    busy = false
                }
            }
            .buttonStyle(.main)
            .disabled(busy)
        }
        .onAppear {
            me = store.me.name
            partner = store.partner.name
        }
    }
}

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false
    @State private var note: String?

    var body: some View {
        NavigationStack {
            Page {
                NamesView(embedded: true)
                VStack(alignment: .leading, spacing: 12) {
                    Passage("Your private link", "It opens your side on a new phone. Don’t share it with anyone, \(store.partner.name) included.")
                    if let token = store.token {
                        ShareLink("Save my link somewhere safe", item: API.link(for: token)).buttonStyle(.quiet)
                    }
                    Button("Make a new link and turn off the old one") { confirming = true }
                        .font(.subheadline)
                        .foregroundStyle(Color.soft)
                        .frame(minHeight: 44)
                    if let note { Text(note).font(.subheadline) }
                }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog("Your old link stops working, and any other phone you use is signed out.", isPresented: $confirming, titleVisibility: .visible) {
                Button("Make a new link") {
                    Task {
                        do {
                            try await store.replaceLink()
                            note = "Done. Save the new one above."
                        } catch { note = error.localizedDescription }
                    }
                }
            }
        }
    }
}
