import Foundation

public enum RoseMK2 {
    public static let service = "0CF12D31-FAC3-4553-BD80-D6832E7B3931"
    public static let id = "rose-budsfeel-mk2"
    public static func matches(_ name: String) -> Bool {
        ["rosebudsfeelmk2","budsfeelmk2"].contains(EarbudFamily.normalize(name))
    }
}

extension RoseMK2 {
    static let modes: [UInt8: NoiseMode] = [1:.anc,2:.off,3:.transparency,4:.windNoise]
    static let model = DeviceModel(raw:.object(["protocolFamily":.string("rose"),
        "function":.object(["gameMode":.bool(true)])]),id:id,name:"ROSE BudsFeel MK2",
        brand:"ROSE",aliases:["BudsFeel MK2"],noiseOptions:[2,1,3,4].compactMap { (v:UInt8) in
            modes[v].map { NoiseOption(mode:$0,writeBytes:[v]) }
        },presets:[])
    static func frame(_ seq:UInt8,_ code:UInt8,_ payload:[UInt8]) -> Data {
        var bytes:[UInt8] = [255,seq,code]
        bytes += payload
        bytes.append(bytes.reduce(0,&+))
        bytes.append(170)
        return Data(bytes)
    }
    public static func query(_ seq:UInt8) -> Data {
        frame(seq,30,[250,1,7,8,9,12,13,14,18,42,43,44,45,46,47,49,50,51,54,55,56,57,58,59,60,61,63,69,70,73])
    }
    public static func noise(_ seq:UInt8,_ mode:NoiseMode) throws -> Data {
        guard let key=modes.first(where:{$0.value==mode})?.key else { throw ProtocolError.unsupported }
        return frame(seq,2,[9,key])
    }
    public static let gestureKeys: [UInt8] = [1,2,3,4,17,18,19,20]
    public static let actions: [UInt8] = [0,1,2,3,8]
    public static func touch(_ seq:UInt8, key:UInt8, action:UInt8) throws -> Data {
        guard gestureKeys.contains(key), actions.contains(action) else { throw ProtocolError.unsupported }
        return frame(seq,3,[1,key,action])
    }
    public static func game(_ seq:UInt8,_ enabled:Bool) -> Data { frame(seq,2,[14,enabled ? 1:0]) }
}

public struct RoseReport {
    public let seq:UInt8, code:UInt8
    public var noise:NoiseMode?
    public var game:Bool?
    public private(set) var gestures = [UInt8:UInt8]()
    public var levels:[UInt8]?
    private mutating func read(_ key:UInt8,_ bytes:[UInt8]) {
        switch (key,bytes.count) {
        case (9,1): noise=RoseMK2.modes[bytes[0]]
        case (14,1) where bytes[0]<2: game=bytes[0]==1
        case (12,3): levels=bytes // Decode each slot independently, including charging flags.
        default: break
        }
    }
    init?(_ frame:[UInt8]) {
        seq=frame[1]; code=frame[2]
        let p=Array(frame.dropFirst(3).dropLast(2))
        switch code {
        case 1: guard p == [254] else { return nil }; return
        case 2,4:
            guard p.count==Int(code), (code==4)==(p[0]==12) else { return nil }
            read(p[0],Array(p.dropFirst()))
        case 21:
            // MK2 reports have a 21-byte touch section before length/type/value entries.
            var i = p.first==1 && p.count>=21 ? 21 : 0
            if i == 21 {
                for j in stride(from:1,to:21,by:2) {
                    if gestures.updateValue(p[j+1],forKey:p[j]) != nil { gestures.removeAll(); break }
                }
            }
            while i<p.count {
                let end=i+1+Int(p[i])
                guard end>=i+3,end<=p.count else { return nil }
                read(p[i+1],Array(p[(i+2)..<end]))
                i=end
            }
        default:return nil
        }
        if noise==nil && game==nil && levels==nil { return nil }
    }
}

public struct RoseDecoder {
    private var buffer:[UInt8]=[]
    public init() {}
    public mutating func feed(_ data:Data) -> [RoseReport] {
        var result:[RoseReport]=[]
        for byte in data {
            if buffer.isEmpty && byte != 221 { continue }
            buffer.append(byte)
            if buffer.count>512 { buffer.removeFirst() }
            guard byte==170,buffer.count>=6 else { continue }
            // A sequence, payload or checksum can itself contain AA.
            for start in buffer.indices where buffer[start]==221 && buffer.count-start>=6 {
                let frame=Array(buffer[start...])
                guard frame.dropLast(2).reduce(0,&+)==frame[frame.count-2],
                      let report=RoseReport(frame) else { continue }
                result.append(report);buffer.removeAll();break
            }
        }
        return result
    }
}
