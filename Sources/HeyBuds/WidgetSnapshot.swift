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
        let noise: String?
        let game: Bool?
        let busy: Bool
        let failed: Bool
    }
    enum Action: String, CaseIterable {
        case off, anc, transparency, windNoise, gameOn, gameOff, refresh
        func link(session: UUID) -> URL {
            URL(string:"budsbloom://mk2/\(session.uuidString)/\(rawValue)")!
        }
        static func parse(_ url:URL, for session:UUID) -> Action? {
            allCases.first { $0.link(session:session).absoluteString == url.absoluteString }
        }
    }
    static let panel = URL(string:"budsbloom://panel")!
}
