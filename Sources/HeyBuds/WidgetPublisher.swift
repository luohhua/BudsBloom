import Foundation
import Network
import WidgetKit

@MainActor final class WidgetPublisher {
    private var listener: NWListener?
    private var current = WidgetSnapshot()
    private var history = CaseHistory()
    private var refresh: Task<Void,Never>?

    func start() {
        let config = NWParameters.tcp
        config.requiredInterfaceType = .loopback
        config.requiredLocalEndpoint = .hostPort(host:"127.0.0.1",port:NWEndpoint.Port(rawValue:WidgetSnapshot.port)!)
        do {
            let server = try NWListener(using:config)
            listener=server
            server.newConnectionHandler = { [weak self] connection in
                Task { @MainActor in
                    guard let self, let data=try? JSONEncoder().encode(self.current.valid(at:.now)) else {
                        connection.cancel(); return
                    }
                    connection.start(queue:.main)
                    connection.send(content:data,contentContext:.finalMessage,isComplete:true,completion:.contentProcessed { _ in
                        connection.cancel()
                    })
                    DispatchQueue.main.asyncAfter(deadline:.now()+2) { connection.cancel() }
                }
            }
            server.stateUpdateHandler = { [weak self] state in
                Task { @MainActor in
                    if case .ready = state { self?.reload() }
                    if case .failed(let error) = state { NSLog("Battery publisher: %@",error.localizedDescription) }
                }
            }
            server.start(queue:.main)
        } catch { NSLog("Battery publisher: %@",error.localizedDescription) }
    }
    func reload() {
        refresh?.cancel()
        refresh=Task {
            do { try await Task.sleep(for:.milliseconds(350)) } catch { return }
            WidgetCenter.shared.reloadTimelines(ofKind:WidgetSnapshot.kind)
        }
    }
    func publish(device:String?, display:BatteryDisplay, controls:WidgetSnapshot.Controls?) {
        var next=WidgetSnapshot(controls:controls)
        if let device, display.items.contains(where: { $0.reading != nil }) {
            for item in display.items {
                let r=item.reading
                let slot:WidgetSnapshot.Slot
                switch item.id {
                case .enclosure:
                    next.cells.append(history.cell(device:device,value:r?.percent,charging:r?.charging ?? false,measured:r?.updatedAt,now:.now))
                    continue
                case .left: slot = .left
                case .right: slot = .right
                case .headphones: slot = .headphones
                case .earbud(let n): slot = n==1 ? .first:.second
                }
                if let r { next.cells.append(.init(slot:slot,percent:r.percent,charging:r.charging)) }
            }
        }
        guard next != current else { return }
        current=next
        reload()
    }
    func stop() {
        current=WidgetSnapshot()
        refresh?.cancel()
        listener?.cancel()
        WidgetCenter.shared.reloadTimelines(ofKind:WidgetSnapshot.kind)
    }
}
