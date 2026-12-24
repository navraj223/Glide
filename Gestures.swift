import Cocoa

enum Control: String, CaseIterable {
    case volume = "Volume", brightness = "Brightness"

    var symbol: String { self == .volume ? "speaker.wave.2.fill" : "sun.max.fill" }
    var floor: Double { self == .volume ? 0 : 0.03 }
    func level(_ current: Double, adding change: Double) -> Double {
        min(1, max(floor, current + change))
    }
}

struct Key: Hashable {
    let flag: NSEvent.ModifierFlags
    let code: UInt16?
    let label: String
    init(_ flags: NSEvent.ModifierFlags, _ name: String, code: UInt16? = nil) {
        flag = flags; label = name; self.code = code
    }
    static let option = Key(.option,"⌥  Option")
    static let control = Key(.control,"⌃  Control")
    static let command = Key(.command,"⌘  Command")
    static let shift = Key(.shift,"⇧  Shift")
    static let allCases = [option,control,command,shift]
    static let mask: NSEvent.ModifierFlags = [.control,.option,.command,.shift]
    static func from(_ flags: NSEvent.ModifierFlags) -> Key? {
        let held = flags.intersection(mask.union(.function))
        return allCases.first { $0.flag == held }
    }
    static func modifiers(_ f: NSEvent.ModifierFlags) -> Key? {
        let held = f.intersection(mask)
        if held.isEmpty { return nil }
        if let single = from(held) { return single }
        return Key(held, symbols(held))
    }
    static func symbols(_ flags: NSEvent.ModifierFlags) -> String {
        [control, option, shift, command].filter { flags.contains($0.flag) }.map { String($0.label.prefix(1)) }.joined()
    }
    static func recorded(_ event: NSEvent) -> Key {
        let f = event.modifierFlags.intersection(mask)
        let code = event.keyCode
        let names: [UInt16:String] = [36:"Return",48:"Tab",49:"Space",51:"Delete",123:"←",124:"→",125:"↓",126:"↑",
            122:"F1",120:"F2",99:"F3",118:"F4",96:"F5",97:"F6",98:"F7",100:"F8",101:"F9",109:"F10",103:"F11",111:"F12"]
        let characters = event.charactersIgnoringModifiers?.uppercased() ?? ""
        let name = names[code] ?? (characters.isEmpty ? "Key \(code)" : characters)
        return Key(f,symbols(f)+name,code:code)
    }
    static func ==(a:Key,b:Key) -> Bool { a.flag == b.flag && a.code == b.code }
    func hash(into hasher:inout Hasher) { hasher.combine(flag.rawValue); hasher.combine(code) }
    var rawValue:String { "\(flag.rawValue):\(code.map(String.init) ?? "-"):\(label)" }
    init?(rawValue: String) {
        if let legacy = Self.allCases.first(where:{$0.label == rawValue}) { self = legacy; return }
        let parts = rawValue.split(separator:":",maxSplits:2)
        guard parts.count == 3, let bits = UInt(parts[0]) else { return nil }
        let flags = NSEvent.ModifierFlags(rawValue:bits).intersection(Self.mask)
        if parts[1] == "-", let m = Self.modifiers(flags) { self = m }
        else if let c = UInt16(parts[1]), c < 256 { self.init(flags,String(parts[2]),code:c) }
        else { return nil }
    }
    static func resolve(_ flags:NSEvent.ModifierFlags, _ keys:[Key], down:(UInt16)->Bool) -> Key? {
        let held = flags.intersection(mask)
        let matches = keys.filter { $0.flag == held && ($0.code.map(down) ?? !flags.contains(.function)) }
        let custom = matches.filter { $0.code != nil }
        return custom.count > 1 ? nil : custom.first ?? matches.first
    }
}

struct Scroll {
    var key: Key?
    var x: Double = 0
    var y: Double
    var natural = true
    var precise = true
    var phase: NSEvent.Phase = .changed
    var momentum: NSEvent.Phase = []
}

enum Response: Equatable {
    case pass, consume, adjust(Control, Double)
}

struct Gesture {
    var volume: Key = .option
    var brightness: Key = .control
    var speed: Double = 1
    var reverse = false
    private var captured = false
    private var horizontal = false
    private var tail = false
    private var last: Double = -10

    mutating func handle(_ e: Scroll, time: Double) -> Response {
        guard e.precise else { return .pass }
        // Inertial events must never change a level or scroll the app underneath.
        if !e.momentum.isEmpty {
            let swallow = tail || captured
            if !e.momentum.intersection([.ended,.cancelled]).isEmpty {
                tail = false
                captured = false
            }
            return swallow ? .consume : .pass
        }
        if !e.phase.intersection([.began,.mayBegin]).isEmpty || time-last > 0.32 {
            captured = false
            horizontal = false
        }
        last = time
        tail = false
        if !e.phase.intersection([.ended,.cancelled]).isEmpty {
            tail = captured
            captured = false
            horizontal = false
            return tail ? .consume : .pass
        }
        guard let key = e.key, key == volume || key == brightness else {
            return captured ? .consume : .pass
        }
        if !captured && abs(e.x) > abs(e.y) { horizontal = true }
        if horizontal { return .pass }
        guard e.y.isFinite, e.y != 0 else { return captured ? .consume : .pass }
        captured = true
        let delta = (e.natural != reverse ? -e.y : e.y) * speed / 650
        return .adjust(key == volume ? .volume : .brightness, min(0.045,max(-0.045,delta)))
    }
}
