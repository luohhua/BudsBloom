import Foundation
import Observation
import HeyBudsBluetooth
import HeyBudsProtocol

@MainActor @Observable final class ListeningTools {
    struct Routing {
        var output:()->BluetoothAudioRoute? = SystemAudio.currentBluetoothOutput
        var mic:()->SystemAudio.Input? = SystemAudio.currentInput
        var builtIn:()->SystemAudio.Input? = SystemAudio.builtInMic
        var change:(SystemAudio.Input,SystemAudio.Input)->Bool = SystemAudio.changeInput
        var observe:(@escaping ()->Void)->()->Void = SystemAudio.observeRouting
    }
    private let routing:Routing
    private let duration:Duration
    private weak var app:AppModel?
    private let defaults:UserDefaults
    private let shortcuts=ListeningShortcuts()
    private var unobserve:(()->Void)?
    private var routingTask:Task<Void,Never>?
    private var timer:Task<Void,Never>?
    private var volumeCheck:Task<Void,Never>?
    private var changedInput:(original:SystemAudio.Input,replacement:SystemAudio.Input,output:BluetoothAudioRoute)?
    private struct Listen {
        let session:UUID
        let route:BluetoothAudioRoute
        var volume:(original:Float,applied:Float)?
        var mode:NoiseMode?
    }
    private var active:Listen?
    var listening:Bool { active != nil }
    private(set) var protection:Bool
    private(set) var shortcutsEnabled:Bool
    private(set) var conflicts:[ListeningShortcuts.Action]=[]
    private(set) var status=""
    private(set) var output:BluetoothAudioRoute?
    private(set) var finishing=false

    init(defaults:UserDefaults,routing:Routing=Routing(),duration:Duration = .seconds(20)) {
        self.routing=routing
        self.duration=duration
        self.defaults=defaults
        protection=defaults.bool(forKey:"bluetoothQualityProtection")
        shortcutsEnabled=defaults.object(forKey:"listeningShortcuts") as? Bool ?? true
    }
    func start(_ app:AppModel) {
        self.app=app
        configureKeys()
        unobserve=routing.observe { [weak self] in
            guard let self else { return }
            self.routingTask?.cancel()
            self.routingTask=Task { [weak self] in
                do { try await Task.sleep(for:.milliseconds(250)) } catch { return }
                self?.updateRouting()
            }
        }
        updateRouting()
    }
    func stop() {
        unobserve?(); unobserve=nil
        routingTask?.cancel()
        shortcuts.stop()
        finish(restoreMode:false)
        restoreInput()
        app=nil
    }
    func enableShortcuts(_ enabled:Bool) {
        shortcutsEnabled=enabled
        defaults.set(enabled,forKey:"listeningShortcuts")
        configureKeys()
    }
    private func configureKeys() {
        shortcuts.stop()
        conflicts=[]
        guard shortcutsEnabled else { return }
        conflicts=shortcuts.install { [weak self] action in
            guard let self else { return }
            switch action {
            case .listen: self.toggleListen()
            case .protect:
                self.setProtection(!self.protection)
                self.app?.notice=self.protection ? L("蓝牙音质保护已开启","Audio protection on") : L("蓝牙音质保护已关闭","Audio protection off")
            }
        }
    }
    func setProtection(_ enabled:Bool) {
        protection=enabled
        defaults.set(enabled,forKey:"bluetoothQualityProtection")
        if !enabled { restoreInput() }
        updateRouting()
    }
    private func restoreInput() {
        defer { changedInput=nil }
        guard let change=changedInput, routing.output() == change.output,
              routing.mic() == change.replacement else { return }
        if !routing.change(change.replacement,change.original) {
            app?.notice=L("未能恢复原麦克风，请检查声音设置。","Check Sound settings to restore the previous microphone.")
        }
    }
    private func updateRouting() {
        output=routing.output()
        if let active, active.route != output { finish() }
        guard protection, let output else {
            changedInput=nil
            status=protection ? L("等待蓝牙音频输出","Waiting for Bluetooth output") : ""
            return
        }
        guard let mic=routing.mic() else {
            status=L("没有可用的输入设备","No input device available")
            return
        }
        if changedInput?.replacement != mic || changedInput?.output != output { changedInput=nil }
        let builtIn=mic.bluetooth ? routing.builtIn() : nil
        switch ListeningPolicy.protection(enabled:protection,bluetoothOutput:true,bluetoothMic:mic.bluetooth,builtInAvailable:builtIn != nil) {
        case .idle: break
        case .keep:
            status=changedInput == nil ? L("已使用非蓝牙麦克风","Using a non-Bluetooth mic") : L("已切换至内建麦克风","Switched to built-in mic")
        case .missing: status=L("未找到内建麦克风，保持当前输入","No built-in mic. Input unchanged.")
        case .switchToBuiltIn:
            if let builtIn, routing.change(mic,builtIn) {
                changedInput=(mic,builtIn,output)
                status=L("正在切换麦克风…","Switching microphone…")
            } else { status=L("无法切换默认麦克风","Could not switch the default mic") }
        }
    }

    func toggleListen() {
        guard let app, !finishing else { return }
        if listening { finish(); return }
        guard let route=routing.output(), route == app.candidate?.audioRoute else {
            app.notice=L("请先将所选耳机设为声音输出。","Select these headphones as your audio output first.")
            return
        }
        var snapshot=Listen(session:app.sessionID,route:route)
        if let level=app.volume.level(route),level.writable,let target=ListeningPolicy.reduced(level.value),
           let after=app.volume.set(target,route) {
            // Core Audio may report the old value until its next property notification.
            snapshot.volume=(level.value,after.value < level.value ? after.value : target)
        }
        let modes=app.model?.noiseOptions.map(\.mode) ?? []
        if app.ready,let mode=app.state.noise,mode != .transparency,modes.contains(mode),modes.contains(.transparency),
           app.canWrite(Command.setNoise,reading:app.model?.isT500 == true ? nil : Command.noise) {
            snapshot.mode=mode
            app.selectNoise(.transparency)
        }
        guard snapshot.volume != nil || snapshot.mode != nil else {
            app.notice=L("当前无法降低音量或切换通透。","Cannot lower volume or switch to transparency.")
            return
        }
        active=snapshot
        if let saved=snapshot.volume {
            // Some Bluetooth endpoints quantize the requested level after the write returns.
            volumeCheck=Task { [weak self,weak app] in
                do { try await Task.sleep(for:.milliseconds(180)) } catch { return }
                guard let self, let app, self.active?.route == route,
                      let actual=app.volume.level(route)?.value,actual < saved.original,
                      abs(actual-saved.applied) < 0.005 else { return }
                self.active?.volume=(saved.original,actual)
            }
        }
        timer=Task { [weak self,duration] in
            do { try await Task.sleep(for:duration) } catch { return }
            self?.finish()
        }
    }
    func finish(restoreMode:Bool=true) {
        volumeCheck?.cancel(); volumeCheck=nil
        timer?.cancel()
        timer=nil
        finishing=false
        guard let app,let snapshot=active else { return }
        if let saved=snapshot.volume {
            if let level=app.volume.level(snapshot.route),level.writable,
               ListeningPolicy.restoreVolume(current:level.value,applied:saved.applied,original:saved.original) {
                _=app.volume.set(saved.original,snapshot.route)
            }
            active?.volume=nil
        }
        guard restoreMode,snapshot.session == app.sessionID,let mode=snapshot.mode,app.ready else {
            active=nil
            return
        }
        // A second press may arrive while the transparency command is in flight.
        if app.operationBusy {
            finishing=true
            timer=Task { [weak self] in
                do { try await Task.sleep(for:.milliseconds(200)) } catch { return }
                self?.finish()
            }
            return
        }
        active=nil
        if app.state.noise == .transparency { app.selectNoise(mode) }
    }
}
