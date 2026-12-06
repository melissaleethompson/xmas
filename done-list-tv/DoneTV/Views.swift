import SwiftUI

// MARK: - Look (matches the web page: sky, sunshine, lime, bubblegum, tangerine, ink outlines)

enum Theme {
    static let sky = Color(red: 0.43, green: 0.78, blue: 1.0)
    static let sun = Color(red: 1.0, green: 0.82, blue: 0.25)
    static let lime = Color(red: 0.78, green: 0.96, blue: 0.20)
    static let pink = Color(red: 1.0, green: 0.49, blue: 0.71)
    static let tang = Color(red: 1.0, green: 0.54, blue: 0.24)
    static let ink = Color(red: 0.09, green: 0.08, blue: 0.11)
    static let cards = [sun, lime, pink, tang]
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
}

enum Route: Hashable { case kid(UUID), parent }

// MARK: - Home: pick who you are

struct ContentView: View {
    @EnvironmentObject var store: Store
    @State private var path: [Route] = []
    @State private var askPin = false

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Theme.sky.ignoresSafeArea()
                VStack(spacing: 60) {
                    Text("Who's here?").font(Theme.title(84)).foregroundStyle(Theme.ink)
                    HStack(spacing: 60) {
                        ForEach(Array(store.data.kids.enumerated()), id: \.element.id) { i, kid in
                            Button { path.append(.kid(kid.id)) } label: {
                                VStack(spacing: 16) {
                                    Image(uiImage: petImage(kid.pets.last ?? (i * 7) % 30)).resizable().scaledToFit().frame(width: 240, height: 240)
                                    Text(kid.name).font(Theme.title(46)).foregroundStyle(Theme.ink)
                                }
                                .frame(width: 380, height: 400)
                                .background(Theme.cards[i % 4])
                            }
                            .buttonStyle(.card)
                        }
                    }
                    .focusSection()
                    Button("Grown-ups") { askPin = true }.font(.title3)
                }
            }
            .navigationDestination(for: Route.self) { r in
                switch r {
                case .kid(let id): KidView(kidID: id)
                case .parent: ParentView()
                }
            }
            .fullScreenCover(isPresented: $askPin) {
                PinPad(title: "Grown-up PIN") { ok in
                    askPin = false
                    if ok { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { path.append(.parent) } }
                }
            }
        }
    }
}

// MARK: - A kid's day

struct KidView: View {
    @EnvironmentObject var store: Store
    let kidID: UUID
    @State private var showParty = false
    @State private var askPin = false
    @State private var showCheck = false
    @State private var unlockedPet: Int?

    private let cols = [GridItem(.fixed(520), spacing: 40), GridItem(.fixed(520), spacing: 40)]

    var body: some View {
        let r = store.record(for: kidID)
        ZStack {
            Theme.sky.ignoresSafeArea()
            if let kid = store.data.kids.first(where: { $0.id == kidID }) {
                HStack(alignment: .top, spacing: 60) {
                    sidebar(kid, r).frame(width: 520)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 28) {
                            let must = r.items.filter(\.isAssigned)
                            let chores = r.items.filter { !$0.isAssigned }
                            if !must.isEmpty {
                                Text("Must do").font(Theme.title(40)).foregroundStyle(Theme.ink)
                                LazyVGrid(columns: cols, alignment: .leading, spacing: 40) { ForEach(must) { card($0) } }.focusSection()
                            }
                            Text("Pick \(store.data.choresNeeded) two-minute chores").font(Theme.title(40)).foregroundStyle(Theme.ink)
                            LazyVGrid(columns: cols, alignment: .leading, spacing: 40) { ForEach(chores) { card($0) } }.focusSection()
                        }
                        .padding(.vertical, 40).padding(.horizontal, 20)
                    }
                }
                .padding(.horizontal, 80).padding(.vertical, 50)
            }
        }
        .fullScreenCover(isPresented: $showParty) {
            Celebration(title: "You did it!", message: "Text \(store.data.checker) so they can come check.", pet: store.data.kids.first { $0.id == kidID }?.pets.last ?? 0,
                        actionTitle: "\(store.data.checker) is here") {
                showParty = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { askPin = true }
            } onClose: { showParty = false }
        }
        .fullScreenCover(isPresented: $askPin) {
            PinPad(title: "\(store.data.checker), enter your PIN") { ok in
                askPin = false
                if ok { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showCheck = true } }
            }
        }
        .fullScreenCover(isPresented: $showCheck) {
            CheckInView(kidID: kidID) { pet in
                showCheck = false
                if let pet { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { unlockedPet = pet } }
            }
        }
        .fullScreenCover(item: Binding(get: { unlockedPet.map { PetBox(n: $0) } }, set: { unlockedPet = $0?.n })) { box in
            Celebration(title: "TV time unlocked!", message: "A new pet joined you. Enjoy your show!", pet: box.n, actionTitle: nil, onAction: {}) { unlockedPet = nil }
        }
    }

    @ViewBuilder private func sidebar(_ kid: Kid, _ r: DayRecord) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            Image(uiImage: petImage(kid.pets.last ?? 0)).resizable().scaledToFit().frame(width: 280, height: 280)
            Text("Hi \(kid.name)!").font(Theme.title(64)).foregroundStyle(Theme.ink)
            Text(statusLine(r)).font(.system(size: 32, weight: .semibold, design: .rounded)).foregroundStyle(Theme.ink)
            HStack(spacing: 14) {
                ForEach(0..<store.data.choresNeeded, id: \.self) { i in
                    Circle().fill(i < store.choresDone(r) ? Theme.lime : Color.white)
                        .overlay(Circle().stroke(Theme.ink, lineWidth: 4)).frame(width: 46, height: 46)
                }
            }
            if store.readyForCheck(r) && !r.unlocked {
                Button("Ask \(store.data.checker) to check") { askPin = true }.font(.title3)
            }
            if kid.pets.count > 1 {
                Text("My pets").font(Theme.title(30)).foregroundStyle(Theme.ink).padding(.top, 10)
                HStack(spacing: 6) {
                    ForEach(Array(kid.pets.suffix(5).enumerated()), id: \.offset) { _, p in
                        Image(uiImage: petImage(p)).resizable().scaledToFit().frame(width: 92, height: 92)
                    }
                }
            }
        }
    }

    private func statusLine(_ r: DayRecord) -> String {
        if r.unlocked { return "TV time unlocked. Enjoy!" }
        if store.readyForCheck(r) { return "All done! Get \(store.data.checker) to check." }
        let left = max(0, store.data.choresNeeded - store.choresDone(r))
        if !store.assignedDone(r) { return "Finish your must-dos and \(left) chore\(left == 1 ? "" : "s") to get the TV back." }
        return "\(left) more chore\(left == 1 ? "" : "s") to get the TV back."
    }

    private func card(_ item: DayItem) -> some View {
        let (icon, bg, note): (String, Color, String?) = {
            switch item.state {
            case .open: return ("square", .white, nil)
            case .done: return ("checkmark.square.fill", Theme.sun, "waiting for a check")
            case .approved: return ("checkmark.seal.fill", Theme.lime, "checked")
            case .retry: return ("arrow.counterclockwise", Theme.pink, "not quite, try again")
            }
        }()
        return Button {
            store.toggle(item, kid: kidID)
            let r = store.record(for: kidID)
            if store.readyForCheck(r) && !r.celebrated && !r.unlocked { store.markCelebrated(kidID); showParty = true }
        } label: {
            HStack(spacing: 22) {
                Image(systemName: icon).font(.system(size: 48, weight: .bold))
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.system(size: 34, weight: .bold, design: .rounded)).multilineTextAlignment(.leading).lineLimit(2)
                    if let note { Text(note).font(.system(size: 22, weight: .semibold, design: .rounded)) }
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.ink)
            .padding(28)
            .frame(width: 520, height: 160, alignment: .leading)
            .background(bg)
        }
        .buttonStyle(.card)
        .disabled(item.state == .approved)
    }
}

struct PetBox: Identifiable { let n: Int; var id: Int { n } }

// MARK: - Grown-up check: approve or send back

struct CheckInView: View {
    @EnvironmentObject var store: Store
    let kidID: UUID
    let onDone: (Int?) -> Void

    var body: some View {
        let r = store.record(for: kidID)
        let waiting = r.items.filter { $0.state == .done }
        ZStack {
            Color.white.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 30) {
                Text("Check each one").font(Theme.title(60)).foregroundStyle(Theme.ink)
                Text("“Not quite” sends it back to try again.").font(.title3).foregroundStyle(.secondary)
                ScrollView {
                    VStack(spacing: 22) {
                        ForEach(waiting) { item in
                            HStack(spacing: 30) {
                                Text(item.title).font(.system(size: 36, weight: .bold, design: .rounded)).foregroundStyle(Theme.ink)
                                Spacer()
                                Button("Done right") { store.approve(item, kid: kidID) }
                                Button("Not quite") { store.reject(item, kid: kidID) }
                            }
                            .focusSection()
                        }
                        if waiting.isEmpty { Text("Nothing waiting.").font(.title2) }
                    }
                }
                HStack(spacing: 30) {
                    if waiting.count > 1 { Button("All done right") { waiting.forEach { store.approve($0, kid: kidID) }; finish() } }
                    Button("Finished checking") { finish() }
                }
            }
            .padding(80)
        }
        .onExitCommand { finish() }
    }

    private func finish() { onDone(store.unlockIfReady(kidID)) }
}

// MARK: - PIN pad built for the remote

struct PinPad: View {
    @EnvironmentObject var store: Store
    let title: String
    let onResult: (Bool) -> Void
    @State private var entered = ""
    @State private var wrong = false

    var body: some View {
        ZStack {
            Theme.sun.ignoresSafeArea()
            VStack(spacing: 40) {
                Text(wrong ? "Try again" : title).font(Theme.title(56)).foregroundStyle(Theme.ink)
                HStack(spacing: 24) {
                    ForEach(0..<4, id: \.self) { i in
                        Circle().fill(i < entered.count ? Theme.ink : Color.white).overlay(Circle().stroke(Theme.ink, lineWidth: 4)).frame(width: 44, height: 44)
                    }
                }
                let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "Cancel", "0", "Delete"]
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(220), spacing: 30), count: 3), spacing: 30) {
                    ForEach(keys, id: \.self) { k in
                        Button { tap(k) } label: {
                            Text(k).font(k.count == 1 ? Theme.title(54) : .system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.ink).frame(width: 220, height: 110).background(Color.white)
                        }
                        .buttonStyle(.card)
                    }
                }
            }
        }
        .onExitCommand { onResult(false) }
    }

    private func tap(_ k: String) {
        switch k {
        case "Cancel": onResult(false)
        case "Delete": if !entered.isEmpty { entered.removeLast() }
        default:
            guard entered.count < 4 else { return }
            entered += k
            if entered.count == 4 {
                if entered == store.data.pin { onResult(true) } else { wrong = true; entered = "" }
            }
        }
    }
}

// MARK: - Celebration with confetti and a hopping pet

struct Celebration: View {
    let title: String
    let message: String
    let pet: Int
    let actionTitle: String?
    let onAction: () -> Void
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hop = false
    @State private var fall = false

    var body: some View {
        ZStack {
            Theme.pink.ignoresSafeArea()
            if !reduceMotion {
                GeometryReader { geo in
                    ForEach(0..<70, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Theme.cards[i % 4] == Theme.pink ? Color.white : Theme.cards[i % 4])
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.ink, lineWidth: 2))
                            .frame(width: 18, height: 28)
                            .rotationEffect(.degrees(fall ? Double(360 + i * 37) : 0))
                            .position(x: CGFloat((i * 137) % Int(max(geo.size.width, 1))), y: fall ? geo.size.height + 60 : -60 - CGFloat((i * 53) % 400))
                            .animation(.linear(duration: 2.5 + Double(i % 7) * 0.35).delay(Double(i % 10) * 0.08), value: fall)
                    }
                }
                .ignoresSafeArea()
            }
            VStack(spacing: 30) {
                Image(uiImage: petImage(pet)).resizable().scaledToFit().frame(width: 360, height: 360)
                    .offset(y: hop ? -30 : 0).rotationEffect(.degrees(hop ? 6 : -6))
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.5).repeatForever(autoreverses: true), value: hop)
                Text(title).font(Theme.title(90)).foregroundStyle(Theme.ink)
                Text(message).font(.system(size: 40, weight: .semibold, design: .rounded)).foregroundStyle(Theme.ink)
                HStack(spacing: 40) {
                    if let actionTitle { Button(actionTitle, action: onAction) }
                    Button("Close", action: onClose)
                }
            }
        }
        .onAppear { hop = true; fall = true }
        .onExitCommand { onClose() }
    }
}

// MARK: - Grown-up settings

struct ParentView: View {
    @EnvironmentObject var store: Store
    @State private var newItem: [UUID: String] = [:]
    @State private var newFamilyChore = ""
    @State private var newKid = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                Text("Grown-ups").font(Theme.title(70))
                ForEach($store.data.kids) { $kid in
                    VStack(alignment: .leading, spacing: 18) {
                        TextField("Name", text: $kid.name).font(.title2)
                        Text("Must-do items every day").font(.headline)
                        ForEach(Array(kid.assigned.enumerated()), id: \.offset) { i, item in
                            HStack { Text(item).font(.title3); Spacer(); Button("Remove") { kid.assigned.remove(at: i); store.resetToday(kid.id) } }
                        }
                        HStack {
                            TextField("Add a must-do, e.g. Homework", text: Binding(get: { newItem[kid.id] ?? "" }, set: { newItem[kid.id] = $0 }))
                            Button("Add") {
                                let t = (newItem[kid.id] ?? "").trimmingCharacters(in: .whitespaces)
                                if !t.isEmpty { kid.assigned.append(t); newItem[kid.id] = ""; store.resetToday(kid.id) }
                            }
                        }
                        HStack(spacing: 30) {
                            Button("Start today over") { store.resetToday(kid.id) }
                            Button("Remove \(kid.name)") { let id = kid.id; DispatchQueue.main.async { store.data.kids.removeAll { $0.id == id } } }
                        }
                    }
                    .padding(30).background(Color.white.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 24))
                }
                HStack { TextField("New kid's name", text: $newKid); Button("Add kid") { let t = newKid.trimmingCharacters(in: .whitespaces); if !t.isEmpty { store.data.kids.append(Kid(name: t)); newKid = "" } } }

                Text("Settings").font(Theme.title(44))
                HStack { Text("Who checks:").font(.title3); TextField("Mom", text: $store.data.checker) }
                HStack { Text("PIN (4 digits):").font(.title3); SecureField("1234", text: $store.data.pin) }
                HStack(spacing: 30) {
                    Text("Two-minute chores needed: \(store.data.choresNeeded)").font(.title3)
                    Button("−") { store.data.choresNeeded = max(1, store.data.choresNeeded - 1) }
                    Button("+") { store.data.choresNeeded = min(6, store.data.choresNeeded + 1) }
                }

                Text("Our family's chores").font(Theme.title(44))
                Text("These replace the starter chores over time, alongside the chores each kid gets checked off most.").font(.headline)
                ForEach(Array(store.data.familyChores.enumerated()), id: \.offset) { i, c in
                    HStack { Text(c).font(.title3); Spacer(); Button("Remove") { store.data.familyChores.remove(at: i) } }
                }
                HStack { TextField("Add a two-minute chore", text: $newFamilyChore); Button("Add") { let t = newFamilyChore.trimmingCharacters(in: .whitespaces); if !t.isEmpty { store.data.familyChores.append(t); newFamilyChore = "" } } }
            }
            .padding(80)
        }
    }
}
