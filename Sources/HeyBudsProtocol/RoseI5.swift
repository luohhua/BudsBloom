import Foundation

// HyperRose EarFeelI5Profile. This model uses GATT, independent of MK2 SPP.
public enum RoseI5 {
    public static let service = "011BF5DA-0000-1000-8000-00805F9B34FB"
    public static let id = "rose-earfree-i5"
    static let name = "ROSESELSA EARFREE i5"
    static let aliases = ["ROSE EARFREE i5","EARFREE i5","EarFeel i5","ROSESELSA EarFeel i5","ROSE EarFeel i5"]
    public static func matches(_ value:String) -> Bool {
        ([name]+aliases).map(EarbudFamily.normalize).contains(EarbudFamily.normalize(value))
    }
    public static let modes:[NoiseMode] = [.anc,.off,.windNoise,.transparency]
    static func flags(_ index:Int) -> [UInt8] { (0..<4).map { $0 == index ? 1 : 0 } }
    static let model = DeviceModel(raw:.object(["protocolFamily":.string("rose"),
        "function":.object(["gameMode":.bool(true)])]),id:id,name:name,brand:"ROSESELSA",
        aliases:aliases,noiseOptions:modes.enumerated().map { NoiseOption(mode:$0.element,writeBytes:flags($0.offset)) },
        presets:[EQPreset(id:0,chinese:"经典",english:"Classic",minimumFirmware:nil),
                 EQPreset(id:2,chinese:"器乐",english:"Instrumental",minimumFirmware:nil),
                 EQPreset(id:3,chinese:"清新",english:"Fresh",minimumFirmware:nil)])

    public enum Key:UInt16,CaseIterable,Sendable {
        case battery=0x101, noise=0x602, depth=0x607, transparency=0x604, eq=0x201, game=0x603
        private func frame(_ payload:[UInt8]) -> Data {
            let cmd = UInt8(truncatingIfNeeded:rawValue) | (payload.isEmpty ? 0 : 128)
            var bytes:[UInt8] = [8,238,0,0,0,UInt8(rawValue >> 8),cmd,UInt8(10+payload.count),0]
            bytes += payload
            bytes.append(bytes.reduce(0,&+))
            return Data(bytes)
        }
        public var query:Data { frame([]) }
        public func write(_ value:UInt8) throws -> Data {
            switch self {
            case .noise where value < 4: return frame(flags(Int(value)))
            case .depth where value < 3, .transparency where value < 3, .game where value < 2:
                return frame([value])
            case .eq where model.presets.contains(where:{$0.id == value}): return frame([value])
            default: throw ProtocolError.unsupported
            }
        }
    }
    public struct Report:Sendable {
        public let key:Key
        public let values:[UInt8]
        public init?(_ data:Data) {
            let b = Array(data)
            guard b.count >= 11, b.starts(with:[9,255,0,0,1]), Int(b[7]) == b.count,
                  b[8] == 0, b.dropLast().reduce(0,&+) == b.last,
                  let field = Key(rawValue:UInt16(b[5]) << 8 | UInt16(b[6])) else { return nil }
            key = field
            switch field {
            case .battery:
                guard b.count == 17, [b[11],b[12],b[15]].contains(where:{$0 <= 100}) else { return nil }
                values = Array(b[11...15])
            case .noise:
                guard b.count == 14, let index = (0..<4).first(where:{ b[9...12].elementsEqual(flags($0)) }) else { return nil }
                values = [UInt8(index)]
            default:
                guard b.count == 11, b[9] <= (field == .eq ? 3 : field == .game ? 1 : 2) else { return nil }
                values = [b[9]]
            }
        }
    }
}
