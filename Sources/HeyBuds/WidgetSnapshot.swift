import Foundation

// Both targets compile this file. The host sends one bounded JSON record then closes.
struct WidgetSnapshot: Codable, Equatable {
    static let kind = "local.budsbloom.app.battery"
    static let port: UInt16 = 49176
    static let historyLifetime: TimeInterval = 3600
    enum Slot: String, Codable { case left, right, first, second, headphones, enclosure }
    struct Cell: Codable, Equatable {
        let slot: Slot
        let percent: Int?
        let charging: Bool
        var historical: Date? = nil
    }
    var cells: [Cell] = []
    var controls: Controls? = nil
    func valid(at date: Date) -> Self {
        guard cells.count <= 3, Set(cells.map(\.slot)).count == cells.count else { return Self() }
        return Self(cells: cells.map { item in
            if let n=item.percent, !(0...100).contains(n) { return Cell(slot:item.slot,percent:nil,charging:false) }
            if let t=item.historical, t>date || date.timeIntervalSince(t)>=Self.historyLifetime {
                return Cell(slot:item.slot,percent:nil,charging:false)
            }
            return item
        }, controls:controls)
    }
}

struct CaseHistory {
    private var known: [String:(Int,Date)] = [:]
    mutating func cell(device:String, value:Int?, charging:Bool, measured:Date?, now:Date) -> WidgetSnapshot.Cell {
        known = known.filter { now.timeIntervalSince($0.value.1) < WidgetSnapshot.historyLifetime }
        if let value, (0...100).contains(value), let measured {
            known[device]=(value,measured)
            return .init(slot:.enclosure,percent:value,charging:charging)
        }
        let old=known[device]
        return .init(slot:.enclosure,percent:old?.0,charging:false,historical:old?.1)
    }
}

extension WidgetSnapshot {
    struct Controls: Codable, Equatable {
        let session: UUID
        let modelName: String
        let singleBattery: Bool
        let modes: [Action]
        let noise: String?
        let game: Bool?
        let busy: Bool
        let failed: Bool

        var interactive: Bool { !modes.isEmpty || game != nil }

        init(session: UUID, modelName: String, singleBattery: Bool, options: [String],
             noise: String?, game: Bool?, busy: Bool, failed: Bool) {
            self.session = session
            self.modelName = String(modelName.prefix(64))
            self.singleBattery = singleBattery
            let supported = Action.noiseModes.filter { options.contains($0.rawValue) }
            modes = supported
            self.noise = noise
            self.game = game
            self.busy = busy
            self.failed = failed
        }

        // Resolve against the current session, never against a cached widget timeline.
        func resolve(_ url: URL) -> Action? {
            guard !busy, let action = Action.parse(url, for: session) else { return nil }
            switch action {
            case .refresh: return action
            case .gameOn: return game == false ? action : nil
            case .gameOff: return game == true ? action : nil
            default: return modes.contains(action) && noise != action.rawValue ? action : nil
            }
        }
    }
    enum Action: String, CaseIterable, Codable {
        case off, anc, transparency, windNoise, adaptive, smart, light, medium, deep
        case gameOn, gameOff, refresh
        static let noiseModes: [Self] = [.off,.anc,.transparency,.windNoise,.adaptive,.smart,.light,.medium,.deep]
        var title: String {
            switch self {
            case .off: return "关闭"
            case .anc: return "降噪"
            case .transparency: return "通透"
            case .windNoise: return "抗风噪"
            case .adaptive: return "自适应"
            case .smart: return "智能"
            case .light: return "轻度"
            case .medium: return "中度"
            case .deep: return "深度"
            case .gameOn: return "开启游戏模式"
            case .gameOff: return "关闭游戏模式"
            case .refresh: return "刷新"
            }
        }
        func link(session: UUID) -> URL {
            URL(string:"budsbloom://device/\(session.uuidString)/\(rawValue)")!
        }
        static func parse(_ url:URL, for session:UUID) -> Action? {
            allCases.first { $0.link(session:session).absoluteString == url.absoluteString }
        }
    }
    static let panel = URL(string:"budsbloom://panel")!
}
