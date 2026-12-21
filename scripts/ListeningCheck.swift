import CoreAudio
import Foundation
import HeyBudsBluetooth
import HeyBudsProtocol

// Isolated host for the standalone check. No real audio writes or global keys.
func L(_ zh:String,_ en:String) -> String { en }

@MainActor final class AppModel {
    var notice:String?
    var volume=SystemAudio.VolumeService()
    var sessionID=UUID()
    var ready=true
    var operationBusy=false
    var candidate:DeviceCandidate?
    var model:DeviceModel?
    var state=DeviceState()
    func canWrite(_ command:UInt16,reading:UInt16?) -> Bool { !operationBusy }
    func selectNoise(_ mode:NoiseMode) { state.noise=mode }
}

@main struct ListeningCheck {
    @MainActor static func main() async throws {
        let suite="ListeningCheck."+UUID().uuidString
        let defaults=UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        defaults.set(false,forKey:"listeningShortcuts")
        let app=AppModel()
        app.model=try ModelCatalog().model(id:RoseMK2.id)
        app.state.noise = .anc
        let route=BluetoothAudioRoute(uid:"mock",objectID:13)
        app.candidate=DeviceCandidate(id:"test",name:"mock",audioConnected:true,classicAddress:nil,audioRoute:route)
        var current:BluetoothAudioRoute?=route
        var volume:Float=0.8
        app.volume.level={ precondition($0 == route); return .init(value:volume,writable:true) }
        app.volume.set={ value,device in
            precondition(device == route)
            volume=value
            return .init(value:value,writable:true)
        }
        let bluetooth=SystemAudio.Input(id:1,uid:"bt",transport:kAudioDeviceTransportTypeBluetooth)
        let usb=SystemAudio.Input(id:2,uid:"usb",transport:kAudioDeviceTransportTypeUSB)
        let mac=SystemAudio.Input(id:3,uid:"builtIn",transport:kAudioDeviceTransportTypeBuiltIn)
        var mic=bluetooth
        var builtIn:SystemAudio.Input?
        var changed:(()->Void)?
        let routing=ListeningTools.Routing(output:{current},mic:{mic},builtIn:{builtIn},change:{ old,new in
            precondition(old == mic); mic=new; return true
        },observe:{ callback in changed=callback; return {changed=nil} })
        let tools=ListeningTools(defaults:defaults,routing:routing,duration:.milliseconds(120))
        tools.start(app)
        defer { tools.stop() }
        precondition(!tools.protection)
        tools.setProtection(true)
        precondition(mic == bluetooth)
        builtIn=mac
        tools.setProtection(true)
        precondition(mic == mac)
        tools.setProtection(false)
        precondition(mic == bluetooth)
        tools.setProtection(true)
        mic=usb
        tools.setProtection(false)
        precondition(mic == usb)
        current=nil
        tools.setProtection(true)
        tools.toggleListen()
        precondition(!tools.listening && volume == 0.8 && mic == usb)
        current=route
        tools.toggleListen()
        precondition(tools.listening && volume == 0.15 && app.state.noise == .transparency)
        tools.toggleListen()
        precondition(!tools.listening && volume == 0.8 && app.state.noise == .anc)
        tools.toggleListen()
        volume=0.42
        app.state.noise = .off
        tools.toggleListen()
        precondition(volume == 0.42 && app.state.noise == .off)
        tools.toggleListen()
        app.operationBusy=true
        tools.toggleListen()
        precondition(tools.finishing && volume == 0.42)
        app.operationBusy=false
        try await Task.sleep(for:.milliseconds(350))
        precondition(!tools.listening && app.state.noise == .off)
        tools.toggleListen()
        app.sessionID=UUID()
        try await Task.sleep(for:.milliseconds(250))
        precondition(!tools.listening && volume == 0.42 && app.state.noise == .transparency)
        app.ready=false
        tools.toggleListen()
        precondition(volume < 0.42)
        try await Task.sleep(for:.milliseconds(250))
        precondition(volume == 0.42 && !tools.listening)
        current=nil
        changed?()
        try await Task.sleep(for:.milliseconds(350))
        precondition(tools.output == nil)
        tools.stop()
        current=route
        app.ready=true
        app.state.noise = .anc
        let live=ListeningTools(defaults:defaults,routing:routing)
        live.start(app)
        live.toggleListen()
        current=BluetoothAudioRoute(uid:"different",objectID:15)
        changed?()
        try await Task.sleep(for:.milliseconds(400))
        precondition(!live.listening && app.state.noise == .anc && volume == 0.42 && mic == usb)
        live.stop()
        print("Audio protection and Quick Listen checks passed")
    }
}
