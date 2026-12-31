import SwiftUI

struct MomentView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    var id: String

    @State private var moment: Moment?
    @State private var error: String?
    @State private var aiFailed = false
    @State private var editing = false
    @State private var deleting = false

    var body: some View {
        Group {
            if let moment, moment.step == .write {
                WriteView(moment: moment) { self.moment = $0 }
                    .safeAreaInset(edge: .top) { writeNote(moment) }
            } else {
                Page {
                    if let moment {
                        Pair(moment: moment, slot: store.me.slot)
                        Text(moment.title).font(.largeTitle.bold())
                        content(moment)
                    } else if error == nil {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 240)
                    }
                    ErrorText(message: error)
                    if error != nil {
                        Button("Try again") {
                            error = nil
                            aiFailed = false
                            Task { await tick() }
                        }
                        .buttonStyle(.main)
                    }
                }
            }
        }
        .navigationTitle(moment?.step == .write ? moment?.title ?? "" : "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if moment != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("More", systemImage: "ellipsis") {
                        Button("Delete this one", systemImage: "trash", role: .destructive) { deleting = true }
                    }
                }
            }
        }
        .confirmationDialog("This deletes both sides, for you and \(store.partner.name), for good.", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete for both of us", role: .destructive) {
                Task {
                    do {
                        try await store.run { try await $0.delete(id) }
                        dismiss()
                    } catch { self.error = error.localizedDescription }
                }
            }
        }
        .sheet(isPresented: $editing) {
            NavigationStack {
                WriteView(moment: moment) { m in
                    moment = m
                    editing = false
                    Task { await tick() }
                }
                .navigationTitle("Your side")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { editing = false } } }
            }
            .fontDesign(.rounded)
        }
        .task(id: "\(phase == .active)\(moment?.step.rawValue ?? "")") {
            while phase == .active, !Task.isCancelled {
                await tick()
                try? await Task.sleep(for: .seconds(6))
            }
        }
    }

    /// Checks where things stand, and starts the AI step when it's this moment's turn for one.
    private func tick() async {
        if error != nil || aiFailed { return }
        do {
            var m = try await store.run { try await $0.moment(id) }
            show(m)
            if m.step == .reflecting || m.step == .building {
                // Kept in its own task so leaving the screen doesn't cancel a reply that's nearly done.
                let step = m.step
                m = try await Task { try await store.run { step == .reflecting ? try await $0.makeCard(id) : try await $0.makeReading(id) } }.value
                show(m)
            }
        } catch is CancellationError {
        } catch let e as URLError where e.code == .cancelled {
        } catch {
            aiFailed = true
            self.error = error.localizedDescription
        }
    }

    private func show(_ m: Moment) {
        guard m != moment else { return }
        withAnimation { moment = m }
    }

    private func act(_ call: @escaping (API) async throws -> Moment) async {
        do { show(try await store.run(call)) } catch { self.error = error.localizedDescription }
    }

    private func writeNote(_ m: Moment) -> some View {
        Text(m.partner.approved
            ? "\(store.partner.name) has shared their side. You’ll see it once you’ve shared yours."
            : "\(store.partner.name) started this one. Write yours without waiting for theirs.")
            .font(.subheadline)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Color.both)
            .foregroundStyle(Color.ink)
    }

    private var changeButton: some View {
        Button("Change what I wrote") { editing = true }.buttonStyle(.quiet)
    }

    @ViewBuilder
    private func content(_ m: Moment) -> some View {
        let partner = store.partner.name
        switch m.step {
        case .write:
            EmptyView()
        case .reflecting:
            if error == nil { Text("Putting your side into a card. This can take up to a minute.") }
        case .building:
            if error == nil { Text("You’ve both shared. Bringing your sides together, which can take up to a minute.") }
        case .review:
            if let mine = m.me, let card = mine.card {
                Text("This is what \(partner) will see, and only this. Change anything that isn’t right.")
                ReviewCard(card: card, slot: store.me.slot, partner: partner) { edited in await act { try await $0.approve(id, card: edited) } }
                    .id(mine.revision)
                changeButton
            }
        case .support:
            SupportView(kind: m.me?.support ?? "", partner: partner)
            changeButton
        case .waiting:
            Passage("Your side is in", "\(m.partner.started ? "\(partner) is working on theirs." : "\(partner) hasn’t written theirs yet.") You’ll both be able to read it once they’re done.")
            ShareLink("Let \(partner) know", item: "I wrote my side of “\(m.title)” in Between Us. Whenever you’re ready, add yours.").buttonStyle(.quiet)
            if let card = m.me?.card { CardPanel(title: "Your card", card: card, slot: store.me.slot) }
            changeButton
        case .read:
            if let r = m.bridge { ReadingView(moment: m, reading: r, act: act) }
        }
    }
}

private let cardParts: [(label: String, path: WritableKeyPath<Card, String>)] = [
    ("What happened", \.happened), ("How I felt", \.felt), ("What I meant", \.meant), ("What I needed", \.needed),
]

private struct ReviewCard: View {
    @State var card: Card
    var slot: Int
    var partner: String
    var share: (Card) async -> Void
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(cardParts, id: \.label) { part in
                Field(label: part.label, text: $card[dynamicMember: part.path], lines: 2...12)
            }
        }
        .panel(.tint(slot))
        Button(busy ? "Sharing…" : "That’s me. Share with \(partner)") {
            Task {
                busy = true
                await share(card)
                busy = false
            }
        }
        .buttonStyle(.main)
        .disabled(busy)
    }
}

private struct CardPanel: View {
    var title: String
    var card: Card
    var slot: Int
    @State private var open = false

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(cardParts.filter { !card[keyPath: $0.path].isEmpty }, id: \.label) { part in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(part.label).font(.subheadline.weight(.semibold))
                        Text(card[keyPath: part.path])
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 14)
        } label: {
            Text(title).font(.headline).foregroundStyle(Color.ink)
        }
        .tint(.ink)
        .panel(.tint(slot))
    }
}

private struct ReadingView: View {
    @Environment(Store.self) private var store
    var moment: Moment
    var reading: Reading
    var act: (@escaping (API) async throws -> Moment) async -> Void
    @State private var adding = false
    @State private var more = ""
    @State private var busy = false

    var body: some View {
        let partner = store.partner.name
        let theirSlot = 1 - store.me.slot
        if moment.stale { notice("\(partner) is adding something to their side. This will update when they’re done.") }
        VStack(alignment: .leading, spacing: 16) {
            Passage("What \(partner) meant", reading.theyMeant)
            Passage("What \(partner) needed", reading.theyNeeded)
        }
        .panel(.tint(theirSlot))
        Passage("Where it crossed", reading.crossed)
        Passage("What you both want", reading.together).panel(.both)
        VStack(alignment: .leading, spacing: 4) {
            Text("Something you could say").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            Text("“\(reading.couldSay.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”")))”").font(.title2)
        }
        Passage("Next time, try this", reading.tryThis)
        if let card = moment.partner.card { CardPanel(title: "\(partner)’s card", card: card, slot: theirSlot) }
        if let card = moment.me?.card { CardPanel(title: "Your card", card: card, slot: store.me.slot) }
        if moment.partner.understood { notice("\(partner) feels understood.") }
        if moment.me?.understood == true, !moment.partner.understood { notice("You feel understood. \(partner) can see that.") }
        if !moment.stale { after(partner) }
    }

    @ViewBuilder
    private func after(_ partner: String) -> some View {
        if adding {
            Field(label: "What’s still missing?", hint: "Say what it got wrong or left out about you. You’ll check your new card before \(partner) sees it.", text: $more, lines: 3...12)
            Button(busy ? "Saving…" : "Update my side") { go { try await $0.addMissing(moment.id, more: more) } }
                .buttonStyle(.main)
                .disabled(busy || more.count < 5)
            Button("Never mind") { adding = false }.buttonStyle(.quiet)
        } else {
            if moment.me?.understood != true {
                Text("Did it get you right?").font(.title3.weight(.semibold))
                Button("I feel understood") { go { try await $0.understood(moment.id) } }.buttonStyle(.main).disabled(busy)
            }
            Button("Something’s missing") { adding = true }.buttonStyle(.quiet)
        }
    }

    private func go(_ call: @escaping (API) async throws -> Moment) {
        Task {
            busy = true
            await act(call)
            busy = false
        }
    }

    private func notice(_ text: String) -> some View {
        Text(text).fontWeight(.medium).panel(.both)
    }
}

/// Shown only to the person who wrote it. Their partner just sees them as not finished yet.
private struct SupportView: View {
    var kind: String
    var partner: String

    var body: some View {
        let selfHarm = kind == "self"
        Text("Let’s pause here. Nothing was shared.").font(.title3.weight(.semibold))
        Text(selfHarm
            ? "Some of what you wrote sounds like you might be thinking about hurting yourself. You deserve a real person right now, more than an app."
            : "Some of what you wrote sounds like you might not feel safe. This app is made for misunderstandings, and it isn’t the right help for that. If you’ve been hurt, threatened or controlled, it isn’t your fault.")
        Text("\(partner) can’t see what you wrote or this message. To them, it just looks like you haven’t finished.")
        VStack(alignment: .leading, spacing: 14) {
            if selfHarm {
                Text("Call or text 988 any time to talk to someone at the Suicide and Crisis Lifeline. It’s free and private.")
                Link("Call 988", destination: URL(string: "tel:988")!).buttonStyle(.main)
                Link("Text 988", destination: URL(string: "sms:988")!).buttonStyle(.quiet)
            } else {
                Text("The National Domestic Violence Hotline is free and private, any time. You can also text START to 88788.")
                Link("Call 1-800-799-7233", destination: URL(string: "tel:18007997233")!).buttonStyle(.main)
                Link("Text 88788", destination: URL(string: "sms:88788")!).buttonStyle(.quiet)
            }
            Text("If you’re in danger right now, call 911.").font(.subheadline).foregroundStyle(Color.soft)
        }
        .panel()
        Text("If that’s not what you meant, change what you wrote and try again.").foregroundStyle(Color.soft)
    }
}
