import Foundation
import HeyBudsProtocol

@MainActor final class RoseSession: AdditionalSession {
    private(set) var state = DeviceState()
    let model: DeviceModel?
    private(set) var ready = false
    var interactive = false
    var onChange: (() -> Void)?
    var onClose: ((String?) -> Void)?
    private let channel: ControlChannel<RoseReport>
    private let operations = RequestGate()
    private var poll: Task<Void,Never>?
    private var seq: UInt8 = 0
    private var generation = UUID()

    init(transport: EarbudTransport, name:String, catalog:ModelCatalog) {
        model = RoseMK2.matches(name) && transport.serviceUUID?.uppercased() == RoseMK2.service
            ? catalog.model(id:RoseMK2.id) : nil
        var decoder = RoseDecoder()
        channel = ControlChannel(transport:transport,timeout:1.5,decode:{ decoder.feed($0) },reset:{ decoder=RoseDecoder() })
        channel.onMessage = { [weak self] report in
            if report.code == 2 || report.code == 4 { self?.apply(report) }
        }
        channel.onClose = { [weak self] reason in self?.close(); self?.onClose?(reason) }
    }

    private(set) var latest: RoseReport?
    private func apply(_ report:RoseReport) {
        if report.code == 21 { latest = report }
        if let levels=report.levels {
            for (slot,value) in zip([BatterySlot.left,.right,.enclosure],levels) {
                // MK2 in-case capture: 4F C9 33. Bit 7 marks charging, FF is absent.
                let percent = Int(value & 0x7F)
                state.batteries[slot] = value != 0xFF && percent <= 100
                    ? BatteryReading(percent:percent, charging:value & 0x80 != 0) : nil
            }
            state.observedQueries.insert(Command.battery)
        }
        if let mode=report.noise { state.noise=mode; state.observedQueries.insert(Command.noise) }
        if let enabled=report.game { state.switches[6]=enabled; state.observedQueries.insert(Command.switches) }
        onChange?()
    }

    private func read() async throws -> RoseReport {
        let token=generation
        for attempt in 0..<3 {
            let n=seq
            seq &+= 1
            do {
                let report = try await channel.request(RoseMK2.query(n),retireOnTimeout:false,
                    matching:{ $0.seq == n && $0.code == 21 })
                guard generation==token else { throw ProtocolError.disconnected }
                apply(report)
                return report
            } catch ProtocolError.timeout(_) where attempt<2 && token==generation {
                try await Task.sleep(for:.milliseconds(120))
                guard token==generation else { throw ProtocolError.disconnected }
            }
        }
        throw ProtocolError.timeout(0)
    }

    func open() async throws {
        guard model != nil else { throw ProtocolError.unsupported }
        let token=generation
        do {
            try await channel.open()
            _ = try await read()
            guard token==generation else { throw ProtocolError.disconnected }
            ready=true; onChange?()
        } catch { if generation==token { close() }; throw error }
    }
    func initialize() async {
        poll?.cancel()
        poll=Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for:.seconds(self?.interactive == true ? 12:30)) } catch { return }
                guard let self,self.ready else { return }
                await self.refresh()
            }
        }
    }
    func refresh() async {
        let token=generation
        do {
            try await operations.acquire(); defer { operations.release() }
            guard ready,token==generation else { return }
            _ = try await read()
        } catch { if token==generation { close(); onClose?(error.localizedDescription) } }
    }
    func close() {
        ready=false; generation=UUID(); poll?.cancel(); poll=nil
        latest=nil; channel.close(); state=DeviceState(); onChange?()
    }
    func canQuery(_ command:UInt16) -> Bool {
        model != nil && [Command.noise,Command.switches,Command.battery].contains(command)
    }
    func canWrite(_ command:UInt16,reading:UInt16?=nil) -> Bool {
        guard ready,command==Command.setNoise || command==Command.setSwitch else { return false }
        let key=command==Command.setNoise ? Command.noise : Command.switches
        return (reading==nil || reading==key) && state.observedQueries.contains(key)
    }
    func setNoise(_ mode:NoiseMode) async throws -> WriteOutcome {
        guard canWrite(Command.setNoise) else { throw ProtocolError.unsupported }
        return try await write(noise:true, { try RoseMK2.noise($0,mode) },matches:{ $0.noise==mode })
    }
    func setFeature(_ feature:FeatureDefinition,enabled:Bool) async throws -> WriteOutcome {
        guard feature==FeatureDefinition("game",6),canWrite(Command.setSwitch) else { throw ProtocolError.unsupported }
        return try await write({ RoseMK2.game($0,enabled) },matches:{ $0.game==enabled })
    }
    func changeGesture(key:UInt8, from old:UInt8, to action:UInt8) async throws -> WriteOutcome {
        let token = generation
        try await operations.acquire()
        defer { operations.release() }
        guard ready, generation == token, old != action, RoseMK2.actions.contains(old) else { throw ProtocolError.unsupported }
        let before = try await read().gestures
        guard before[key] == old, RoseMK2.gestureKeys.allSatisfy({before[$0] != nil}) else { throw ProtocolError.readbackMismatch }
        let command = try RoseMK2.touch(seq,key:key,action:action)
        seq &+= 1
        try await channel.send(command)
        var expected = before
        expected[key] = action
        for delay in [300,700,1200,1800] {
            try await Task.sleep(for:.milliseconds(delay))
            guard ready, generation == token else { throw ProtocolError.disconnected }
            let actual = try await read().gestures
            if actual == expected { return .confirmed }
            if actual != before { break }
        }
        throw ProtocolError.readbackMismatch
    }

    private func write(noise:Bool=false, _ build:(UInt8)throws->Data,matches:(RoseReport)->Bool) async throws -> WriteOutcome {
        let token=generation
        try await operations.acquire(); defer { operations.release() }
        guard ready,token==generation else { throw ProtocolError.disconnected }
        let bytes=try build(seq)
        seq &+= 1
        try await channel.send(bytes)
        // An ACK only confirms receipt. Only fresh status can confirm a change.
        // MK2 acknowledged in <40 ms, but reported the previous ANC mode for
        // 2–4 seconds. Poll status only, never retransmit the mode command.
        let delays = noise ? [800,700,600,650,800,850,1000] : [180,180]
        for delay in delays {
            try await Task.sleep(for:.milliseconds(delay))
            guard token==generation else { throw ProtocolError.disconnected }
            if matches(try await read()) { return .confirmed }
        }
        throw ProtocolError.readbackMismatch
    }
}
