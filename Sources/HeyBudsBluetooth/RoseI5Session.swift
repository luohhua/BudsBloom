import Foundation
import HeyBudsProtocol

@MainActor final class RoseI5Session: AdditionalSession {
    private(set) var state = DeviceState()
    let model: DeviceModel?
    private(set) var ready = false
    var interactive = false
    var onChange: (() -> Void)?
    var onClose: ((String?) -> Void)?
    private let channel:ControlChannel<RoseI5.Report>
    private let operations = RequestGate()
    private var poll:Task<Void,Never>?
    private var generation = UUID()
    private(set) var levels:[RoseI5.Key:UInt8] = [:]

    init(transport:EarbudTransport,name:String,catalog:ModelCatalog) {
        model = RoseI5.matches(name) && transport.serviceUUID?.uppercased() == RoseI5.service
            ? catalog.model(id:RoseI5.id) : nil
        // Each GATT notification fits in one default ATT payload (11–17 bytes).
        channel = ControlChannel(transport:transport,timeout:1,decode:{ RoseI5.Report($0).map { [$0] } ?? [] },reset:{})
        channel.onMessage = { [weak self] in self?.apply($0) }
        channel.onClose = { [weak self] reason in self?.close(); self?.onClose?(reason) }
    }

    private func apply(_ report:RoseI5.Report) {
        let values = report.values
        let value = values[0]
        switch report.key {
        case .battery:
            for (slot,index) in [(BatterySlot.left,0),(.right,1),(.enclosure,4)] {
                state.batteries[slot] = values[index] <= 100
                    ? BatteryReading(percent:Int(values[index]),charging:index < 2 && values[index+2] == 1) : nil
            }
            state.observedQueries.insert(Command.battery)
        case .noise:
            state.noise = RoseI5.modes[Int(value)]
            state.observedQueries.insert(Command.noise)
        case .game:
            state.switches[6] = value == 0
            state.observedQueries.insert(Command.switches)
        case .eq:
            state.eq = value
            state.observedQueries.insert(Command.equalizer)
        case .depth,.transparency: levels[report.key] = value
        }
        onChange?()
    }

    private func queryAll() async throws {
        let token = generation
        for key in RoseI5.Key.allCases {
            guard token == generation else { throw ProtocolError.disconnected }
            try await channel.send(key.query)
            try await Task.sleep(for:.milliseconds(100))
        }
        guard token == generation else { throw ProtocolError.disconnected }
    }
    func open() async throws {
        guard model != nil else { throw ProtocolError.unsupported }
        let token = generation
        do {
            try await channel.open()
            try await Task.sleep(for:.milliseconds(120))
            guard token == generation else { throw ProtocolError.disconnected }
            try await queryAll()
            if state.observedQueries.isEmpty && levels.isEmpty { throw ProtocolError.timeout(0) }
            ready = true
            onChange?()
        } catch { if token == generation { close() }; throw error }
    }
    func initialize() async {
        poll?.cancel()
        poll=Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for:.seconds(20)) } catch { return }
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
            try await queryAll()
        } catch { if token==generation { close(); onClose?(error.localizedDescription) } }
    }
    func close() {
        ready=false; generation=UUID(); poll?.cancel(); poll=nil
        levels.removeAll(); channel.close(); state=DeviceState(); onChange?()
    }
    func canQuery(_ command:UInt16) -> Bool {
        model != nil && [Command.noise,Command.switches,Command.equalizer,Command.battery].contains(command)
    }
    func canWrite(_ command:UInt16,reading:UInt16?=nil) -> Bool {
        let keys = [Command.setNoise:Command.noise,Command.setSwitch:Command.switches,Command.setEQ:Command.equalizer]
        guard ready, let key=keys[command] else { return false }
        return (reading == nil || reading == key) && state.observedQueries.contains(key)
    }
    func setNoise(_ mode:NoiseMode) async throws -> WriteOutcome {
        guard let index=RoseI5.modes.firstIndex(of:mode) else { throw ProtocolError.unsupported }
        return try await write(.noise,UInt8(index))
    }
    func setFeature(_ feature:FeatureDefinition,enabled:Bool) async throws -> WriteOutcome {
        guard feature == FeatureDefinition("game",6) else { throw ProtocolError.unsupported }
        return try await write(.game,enabled ? 0 : 1)
    }
    func setEQ(_ id:UInt8) async throws -> WriteOutcome { try await write(.eq,id) }

    func write(_ key:RoseI5.Key,_ value:UInt8) async throws -> WriteOutcome {
        let token = generation
        try await operations.acquire()
        defer { operations.release() }
        guard ready, token == generation else { throw ProtocolError.disconnected }
        let commands:[RoseI5.Key:UInt16] = [.noise:Command.setNoise,.game:Command.setSwitch,.eq:Command.setEQ]
        guard commands[key].map({canWrite($0)}) ?? (levels[key] != nil) else { throw ProtocolError.unsupported }
        try await channel.send(key.write(value))
        for delay in [200,500,900] {
            try await Task.sleep(for:.milliseconds(delay))
            guard ready, token == generation else { throw ProtocolError.disconnected }
            let response = try await channel.request(key.query,retireOnTimeout:false,matching:{ $0.key == key })
            if response.values == [value] { return .confirmed }
        }
        throw ProtocolError.readbackMismatch
    }
}
