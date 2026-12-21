import Foundation
import HeyBudsProtocol
import HeyBudsBluetooth

func hex(_ string:String) -> Data { Data(string.split(separator:" ").map { UInt8($0,radix:16)! }) }

@MainActor final class Replay:EarbudTransport {
    var onEvent:((TransportEvent)->Void)?
    let label="Replay",serviceUUID:String?=RoseMK2.service
    var status=hex("dd 00 15 01 01 00 02 01 03 02 04 08 05 00 11 00 12 01 13 03 14 08 15 00 02 07 00 02 08 01 02 09 03 04 0c 5f 63 ff 04 0d 02 00 03 02 0e 00 02 12 01 03 2a 05 04 02 2b 00 02 2c 03 02 2d 03 02 2e 02 02 2f 00 02 32 01 05 36 01 01 00 01 42 aa")
    func open() async throws {}
    func close() {}
    var ignoreWrites=false
    var pendingMode:UInt8?
    var staleQueries=0
    func send(_ bytes:Data) async throws {
        if bytes[2]==3 {
            precondition(bytes[3]==1 && bytes[4]==3)
            if !ignoreWrites { status[9]=bytes[5] }
        } else if bytes[2]==2 {
            guard !ignoreWrites else { return }
            if bytes[3]==9 { pendingMode=bytes[4] }
            else { status[45]=bytes[4] }
        } else {
            precondition(bytes==RoseMK2.query(bytes[1]))
            if let mode=pendingMode {
                if staleQueries>0 { staleQueries-=1 }
                else { status[32]=mode; pendingMode=nil }
            }
            status[1]=bytes[1]
            status[77]=status.prefix(77).reduce(0,&+)
            onEvent?(.data(status.prefix(14)))
            onEvent?(.data(status.dropFirst(14)))
        }
    }
}

// Synthetic notifications, not captures from an i5.
@MainActor final class I5Replay:EarbudTransport {
    var onEvent:((TransportEvent)->Void)?
    let label="BLE",serviceUUID:String?=RoseI5.service
    var payloads:[RoseI5.Key:[UInt8]] = [
        .battery:[0,0,81,72,0,1,255],.noise:[0,1,0,0],.game:[1],.eq:[0],.depth:[1],.transparency:[2]
    ]
    func open() async throws {}
    func close() {}
    func send(_ bytes:Data) async throws {
        precondition(bytes.dropLast().reduce(0,&+) == bytes.last)
        let key = RoseI5.Key(rawValue:UInt16(bytes[5]) << 8 | UInt16(bytes[6] & 127))!
        if bytes[6] >= 128 {
            payloads[key] = Array(bytes.dropFirst(9).dropLast())
            return
        }
        let payload = payloads[key]!
        var frame:[UInt8] = [9,255,0,0,1,bytes[5],bytes[6],UInt8(payload.count+10),0]
        frame += payload
        frame.append(frame.reduce(0,&+))
        onEvent?(.data(Data(frame)))
    }
}

@main struct RoseCheck {
    @MainActor static func main() async throws {
        let catalog=try ModelCatalog()
        let name="ROSE BudsFeel MK2"
        print("Catalog",catalog.models.count)
        precondition(catalog.models.count==286 && catalog.family(name:name) == .rose)
        precondition(catalog.family(name:"ROSE Ceramics U") != .rose)
        precondition(RoseMK2.query(0)==hex("ff 00 1e fa 01 07 08 09 0c 0d 0e 12 2a 2b 2c 2d 2e 2f 31 32 33 36 37 38 39 3a 3b 3c 3d 3f 45 46 49 e9 aa"))
        let i5Name = "ROSESELSA EARFREE i5"
        for alias in [i5Name,"ROSE EARFREE i5","EarFeel i5"] {
            precondition(catalog.family(name:alias) == .rose && EarbudFamily.rose.transportKinds(for:alias) == ["BLE"])
        }
        precondition(!RoseI5.matches(i5Name+" Pro") && EarbudFamily.rose.transportKinds(for:name) == ["RFCOMM"])
        let wind = try RoseI5.Key.noise.write(2)
        let game = try RoseI5.Key.game.write(0)
        precondition(wind == hex("08 EE 00 00 00 06 82 0E 00 00 00 01 00 8D"))
        precondition(game == hex("08 EE 00 00 00 06 83 0B 00 00 8A"))
        precondition(RoseI5.Report(hex("09 FF 00 00 01 06 03 0B 00 00 00")) == nil)
        do { _ = try RoseI5.Key.eq.write(1); fatalError() } catch ProtocolError.unsupported {}
        let i5 = DeviceSession(transport:I5Replay(),name:i5Name,catalog:catalog)
        try await i5.open()
        precondition(i5.ready && i5.model?.id == RoseI5.id && i5.state.noise == .off)
        precondition(i5.state.batteries[.left]?.percent == 81 && i5.state.batteries[.right]?.charging == true && i5.state.batteries[.enclosure] == nil)
        _ = try await i5.setNoise(.anc)
        _ = try await i5.setI5Level(.depth,value:2)
        _ = try await i5.setI5Level(.transparency,value:0)
        _ = try await i5.setEQ(3)
        _ = try await i5.setFeature(i5.gameFeature!,enabled:true)
        precondition(i5.state.noise == .anc && i5.state.eq == 3 && i5.state.switches[6] == true)
        precondition(i5.i5Level(.depth) == 2 && i5.i5Level(.transparency) == 0)
        i5.close()
        print("i5 simulated BLE checks passed")
        let replay=Replay()
        var decoder=RoseDecoder()
        var bad=replay.status
        bad[1]=1
        precondition(decoder.feed(bad).isEmpty)
        let reports=decoder.feed(hex("dd 00 01 fe dc aa")+replay.status)
        precondition(reports.count==2 && reports.last?.noise == .transparency)
        let sim=DeviceSession(transport:replay,name:name,catalog:catalog)
        try await sim.open()
        precondition(sim.ready && sim.state.batteries[.left]?.percent==95 && sim.state.batteries[.right]?.percent==99 && sim.state.batteries[.enclosure]==nil)
        replay.status.replaceSubrange(35...37,with:hex("4f c9 33"))
        await sim.refresh()
        precondition(sim.state.batteries[.left]?.percent==79 && sim.state.batteries[.right]?.percent==73)
        precondition(sim.state.batteries[.right]?.charging==true && sim.state.batteries[.enclosure]?.percent==51)
        replay.status.replaceSubrange(35...37,with:hex("7f ff 33"))
        await sim.refresh()
        precondition(sim.state.batteries.count==1 && sim.state.batteries[.enclosure]?.percent==51)
        precondition(sim.roseReport?.gestures[3]==2 && sim.roseReport?.gestures[19]==3)
        do { _ = try RoseMK2.touch(1,key:5,action:3); fatalError() } catch ProtocolError.unsupported {}
        do { _ = try RoseMK2.touch(1,key:3,action:9); fatalError() } catch ProtocolError.unsupported {}
        _ = try await sim.changeRoseGesture(key:3,from:2,to:3)
        precondition(sim.roseReport?.gestures[3]==3)
        _ = try await sim.changeRoseGesture(key:3,from:3,to:2)
        do { _ = try await sim.changeRoseGesture(key:3,from:3,to:1); fatalError() } catch ProtocolError.readbackMismatch {}
        replay.staleQueries=5
        for mode in [NoiseMode.anc,.off,.windNoise,.transparency] {
            _ = try await sim.setNoise(mode)
            precondition(sim.state.noise==mode)
        }
        guard let game=sim.gameFeature,sim.canSetFeature(game) else { fatalError("game missing") }
        for enabled in [true,false] { _ = try await sim.setFeature(game,enabled:enabled) }
        replay.ignoreWrites=true
        do { _ = try await sim.setNoise(.anc); fatalError("unconfirmed") } catch ProtocolError.readbackMismatch {}
        sim.close()
        print("Replay OK")
        if CommandLine.arguments.contains("--live") {
            let devices=await Discovery.paired(catalog:catalog)
            let matches=devices.filter { $0.audioConnected && $0.family == .rose && RoseMK2.matches($0.name) }
            guard matches.count==1,let d=matches.first else { print("No unique connected MK2");exit(2) }
            let t=try ControlTransportFactory.make(device:d,family:.rose,kind:"RFCOMM")
            let live=DeviceSession(transport:t,name:d.protocolName,catalog:catalog)
            defer { live.close() }
            do {
                try await live.open()
                print("MK2",live.ready,live.state.batteries.mapValues(\.percent),live.state.noise as Any,live.state.switches)
            } catch { print("Live error",error); live.close(); exit(3) }
        }
    }
}
