import SwiftUI

// MARK: - Data

enum ItemState: String, Codable { case open, done, approved, retry }

struct DayItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var isAssigned: Bool
    var state: ItemState = .open
}

struct DayRecord: Codable {
    var day: String
    var items: [DayItem]
    var unlocked = false
    var celebrated = false
}

struct Kid: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var assigned: [String] = []      // parent-assigned items, required every day
    var pets: [Int] = []             // pet numbers earned (0...29)
    var points = 0                   // 1 per approved item, never shown to kids
    var history: [String: Int] = [:] // chore title -> times approved (used to personalise)
}

struct AppData: Codable {
    var kids: [Kid] = [Kid(name: "Kid 1"), Kid(name: "Kid 2")]
    var pin = "1234"
    var checker = "Mom"
    var choresNeeded = 3
    var familyChores: [String] = []  // chores the family really does; replace starters over time
    var days: [String: DayRecord] = [:] // key: "<kid id>|<day>"
}

// MARK: - Starter two-minute chores (bare minimum, building the habit)

let starterChores = [
    "Put 5 things away", "Wipe one counter", "Take out one bag of trash", "Load 5 dishes",
    "Fold 5 pieces of laundry", "Put shoes by the door", "Water one plant", "Clear the coffee table",
    "Fill the pet's water bowl", "Put dirty clothes in the hamper", "Wipe the bathroom sink", "Make your bed",
    "Empty one small bin", "Put away one grocery bag", "Refill the toilet paper", "Take dishes to the kitchen",
    "Hang up a clean towel", "Put toys in a bin", "Wipe the mirror", "Carry laundry to the machine",
    "Tidy one shelf", "Sweep one small spot", "Unload 5 dishes", "Pick up your floor"
]

// Stable hash and seeded random (Swift's hashValue changes every launch, so it can't be used)
func stableHash(_ s: String) -> UInt64 {
    var h: UInt64 = 1469598103934665603
    for b in s.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
    return h
}
struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func next() -> UInt64 {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return state
    }
}

func todayKey(_ d: Date = Date()) -> String {
    let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
    return "\(c.year!)-\(c.month!)-\(c.day!)"
}

var isFestive: Bool {
    let c = Calendar.current.dateComponents([.month, .day], from: Date())
    return c.month == 12 || (c.month == 1 && (c.day ?? 99) <= 6)
}

func petImage(_ n: Int) -> UIImage {
    let name = String(format: isFestive ? "pet-festive-%02d" : "pet-%02d", n)
    return UIImage(named: name) ?? UIImage(named: String(format: "pet-%02d", n)) ?? UIImage()
}

// MARK: - Store

final class Store: ObservableObject {
    @Published var data: AppData { didSet { save() } }
    private let key = "doneTV.v1"

    init() {
        if let raw = UserDefaults.standard.data(forKey: key),
           let d = try? JSONDecoder().decode(AppData.self, from: raw) {
            data = d
        } else {
            data = AppData()
        }
    }

    // tvOS keeps UserDefaults (up to about 500 KB); everything here is tiny.
    private func save() {
        if let raw = try? JSONEncoder().encode(data) { UserDefaults.standard.set(raw, forKey: key) }
    }

    func kidIndex(_ id: UUID) -> Int? { data.kids.firstIndex { $0.id == id } }

    /// Six two-minute chores for this kid today: their own most-done chores and the family's list first, starters fill the rest.
    func sixChores(for kid: Kid, day: String) -> [String] {
        var rng = SeededRandom(stableHash(kid.id.uuidString + day))
        let mine = kid.history.filter { $0.value >= 2 }.sorted { $0.value > $1.value }.map(\.key)
        var picks: [String] = []
        for t in (mine.prefix(6).shuffled(using: &rng) + data.familyChores.shuffled(using: &rng)) where picks.count < 4 && !picks.contains(t) {
            picks.append(t)
        }
        for t in starterChores.shuffled(using: &rng) where picks.count < 6 && !picks.contains(t) {
            picks.append(t)
        }
        return picks
    }

    func record(for kidID: UUID) -> DayRecord {
        let day = todayKey(), k = "\(kidID.uuidString)|\(day)"
        if let r = data.days[k] { return r }
        guard let kid = data.kids.first(where: { $0.id == kidID }) else { return DayRecord(day: day, items: []) }
        let items = kid.assigned.map { DayItem(title: $0, isAssigned: true) } + sixChores(for: kid, day: day).map { DayItem(title: $0, isAssigned: false) }
        return DayRecord(day: day, items: items) // not saved until something changes, so views can call this safely
    }

    private func update(_ kidID: UUID, _ change: (inout DayRecord) -> Void) {
        var r = record(for: kidID)
        change(&r)
        var d = data
        d.days["\(kidID.uuidString)|\(todayKey())"] = r
        data = d
        pruneOldDays()
    }

    func toggle(_ item: DayItem, kid: UUID) {
        update(kid) { r in
            guard let i = r.items.firstIndex(where: { $0.id == item.id }) else { return }
            switch r.items[i].state {
            case .open, .retry: r.items[i].state = .done
            case .done: r.items[i].state = .open
            case .approved: break
            }
        }
    }

    func choresDone(_ r: DayRecord) -> Int { r.items.filter { !$0.isAssigned && ($0.state == .done || $0.state == .approved) }.count }
    func assignedDone(_ r: DayRecord) -> Bool { r.items.filter(\.isAssigned).allSatisfy { $0.state == .done || $0.state == .approved } }
    func readyForCheck(_ r: DayRecord) -> Bool { assignedDone(r) && choresDone(r) >= data.choresNeeded }
    func allApproved(_ r: DayRecord) -> Bool {
        r.items.filter(\.isAssigned).allSatisfy { $0.state == .approved } &&
        r.items.filter { !$0.isAssigned && $0.state == .approved }.count >= data.choresNeeded
    }

    func markCelebrated(_ kid: UUID) { update(kid) { $0.celebrated = true } }

    func approve(_ item: DayItem, kid: UUID) {
        update(kid) { r in
            if let i = r.items.firstIndex(where: { $0.id == item.id }), r.items[i].state == .done { r.items[i].state = .approved }
        }
        if let k = kidIndex(kid) {
            data.kids[k].points += 1
            if !item.isAssigned { data.kids[k].history[item.title, default: 0] += 1 }
        }
    }

    func reject(_ item: DayItem, kid: UUID) {
        update(kid) { r in
            if let i = r.items.firstIndex(where: { $0.id == item.id }) { r.items[i].state = .retry }
            r.celebrated = false
        }
    }

    /// Call after approvals. Unlocks the TV for today and gives a new pet the first time.
    @discardableResult
    func unlockIfReady(_ kid: UUID) -> Int? {
        let r = record(for: kid)
        guard allApproved(r), !r.unlocked, let k = kidIndex(kid) else { return nil }
        update(kid) { $0.unlocked = true }
        let pet = Int.random(in: 0..<30)
        data.kids[k].pets.append(pet)
        return pet
    }

    func resetToday(_ kid: UUID) { data.days.removeValue(forKey: "\(kid.uuidString)|\(todayKey())") }

    private func pruneOldDays() {
        let keep = Set((0...14).compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: Date()) }.map { todayKey($0) })
        let kept = data.days.filter { keep.contains(String($0.key.split(separator: "|").last ?? "")) }
        if kept.count != data.days.count { data.days = kept }
    }
}
