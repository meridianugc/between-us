import SwiftUI

/// Where someone writes their side. With no moment, it starts a new one.
struct WriteView: View {
    @Environment(Store.self) private var store
    var moment: Moment?
    var done: (Moment) -> Void

    @State private var title = ""
    @State private var text = ""
    @State private var secret = ""
    @State private var showSecret = false
    @State private var error: String?
    @State private var busy = false
    @State private var loaded = false

    private var key: String { moment?.id ?? "new" }

    var body: some View {
        Page {
            if moment == nil {
                Field(label: "What should you both call it?", hint: "\(store.partner.name) will see this, so keep it neutral. “Saturday dinner” works.", text: $title)
            }
            Field(label: "What happened, for you?", hint: "Say it how you’d say it to a friend. How it felt, what you were trying to do, what you wish had happened. \(store.partner.name) only sees the card you approve next.", text: $text, lines: 8...24)
            if showSecret {
                Field(label: "Just for the app", hint: "This helps it understand you. It’s told to leave this off your card, and you check the card before it’s shared.", text: $secret, lines: 3...12)
            } else {
                Button("Add something to keep private", systemImage: "lock") { showSecret = true }
                    .font(.headline)
                    .frame(minHeight: 44)
            }
            ErrorText(message: error)
            Button(busy ? "Saving…" : "See my card") { Task { await save() } }
                .buttonStyle(.main)
                .disabled(busy)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            title = Drafts.load(key + ".title") ?? ""
            text = Drafts.load(key + ".text") ?? moment?.me?.raw.text ?? ""
            secret = Drafts.load(key + ".secret") ?? moment?.me?.raw.secret ?? ""
            showSecret = !secret.isEmpty
        }
        .onChange(of: title) { Drafts.save(key + ".title", title) }
        .onChange(of: text) { Drafts.save(key + ".text", text) }
        .onChange(of: secret) { Drafts.save(key + ".secret", secret) }
        .interactiveDismissDisabled(busy)
    }

    private func save() async {
        busy = true
        error = nil
        do {
            let saved = try await store.run { api in
                if let moment { return try await api.write(moment.id, text: text, secret: secret) }
                return try await api.start(title: title, text: text, secret: secret)
            }
            Drafts.clear(key + ".title", key + ".text", key + ".secret")
            done(saved)
        } catch { self.error = error.localizedDescription }
        busy = false
    }
}
