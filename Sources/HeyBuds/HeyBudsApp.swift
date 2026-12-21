import SwiftUI
import AppKit
import UserNotifications
import HeyBudsProtocol
import HeyBudsBluetooth

@main struct HeyBudsApp:App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    var body:some Scene { Settings { EmptyView() } }
}

@MainActor final class AppDelegate:NSObject,NSApplicationDelegate,NSPopoverDelegate,UNUserNotificationCenterDelegate {
    private var model:AppModel!
    private var statusItem:NSStatusItem!
    private let popover=NSPopover()
    private let batteryPublisher=WidgetPublisher()
    private var eventMonitor:Any?
    private var localMonitor:Any?
    private var observers:[NSObjectProtocol]=[]
    #if DEBUG
    private var previewWindow:NSWindow?
    #endif
    private var launchTask:Task<Void,Never>?
    private var showWhenReady=false
    private let connectionToast=ConnectionToastController()
    private var announcements:[(device:DeviceCandidate,disconnected:Bool)]=[]
    private var explicitAccess=false
    private lazy var connectedIcon=menuIcon(EarbudIcon.pair)
    private lazy var disconnectedIcon=menuIcon(EarbudIcon.enclosure)
    private func menuIcon(_ name:String) -> NSImage? {
        let image=NSImage(systemSymbolName:name,accessibilityDescription:AppIdentity.name)
        image?.isTemplate=true
        return image
    }
    private var lastStatusKey = ""
    private func configureStatusButton(_ button:NSStatusBarButton, connected:Bool, battery:String="", slots:Int=0) {
        let key = "\(connected):\(slots):\(battery)"
        guard key != lastStatusKey else { return }
        lastStatusKey = key
        let symbol = connected ? connectedIcon : disconnectedIcon
        let font = NSFont.monospacedDigitSystemFont(ofSize:11, weight:.medium)
        let attributes: [NSAttributedString.Key:Any] = [.font:font,.foregroundColor:NSColor.black]
        let column = ceil(("100%" as NSString).size(withAttributes:attributes).width) + 3
        let size = NSSize(width:20 + CGFloat(slots)*column,height:18)
        // Pin the symbol to one canvas even when the case stops reporting.
        let image = NSImage(size:size,flipped:false) { _ in
            if let symbol {
                let scale = min(18 / symbol.size.width,16 / symbol.size.height)
                let w = symbol.size.width * scale, h = symbol.size.height * scale
                symbol.draw(in:NSRect(x:(20-w)/2,y:(18-h)/2,width:w,height:h))
            } else {
                ("B" as NSString).draw(at:NSPoint(x:6,y:2),withAttributes:attributes)
            }
            for (index,value) in battery.split(separator:" ").prefix(slots).enumerated() {
                let text = String(value) as NSString
                let bounds = text.size(withAttributes:attributes)
                text.draw(at:NSPoint(x:20+CGFloat(index+1)*column-bounds.width,y:floor((18-bounds.height)/2)),withAttributes:attributes)
            }
            return true
        }
        image.isTemplate=true
        let length = size.width + 8
        if statusItem.length != length { statusItem.length = length }
        button.image=image
        button.appearsDisabled = !connected
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        NSApp.setActivationPolicy(.accessory)
        let otherControllers=[Bundle.main.bundleIdentifier ?? AppIdentity.bundleID,AppIdentity.legacyBundleID,"local.heybuds.app"]
            .flatMap { NSRunningApplication.runningApplications(withBundleIdentifier:$0) }
            .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
        guard otherControllers.isEmpty else {
            if otherControllers.contains(where:{$0.bundleIdentifier != AppIdentity.bundleID}) {
                let alert=NSAlert();alert.messageText=AppIdentity.name
                alert.informativeText="请先退出HeyBuds 或 EncoBar，再打开 BudsBloom。 / Quit HeyBuds or EncoBar before opening BudsBloom."
                alert.runModal()
            }
            NSApp.terminate(nil);return
        }
        AppIdentity.migrateLegacyPreferences()
        statusItem=NSStatusBar.system.statusItem(withLength:28)
        statusItem.autosaveName = "BudsBloom.MainStatusItem"
        if let button=statusItem.button {
            button.target=self
            button.action=#selector(togglePanel)
            button.imagePosition = .imageOnly
            configureStatusButton(button,connected:false)
        }
        showWhenReady=showWhenReady || CommandLine.arguments.contains("--show")
        launchTask=Task { [weak self] in
            do {
                let catalog=try await Task.detached(priority:.userInitiated) { try ModelCatalog() }.value
                guard !Task.isCancelled else { return }
                self?.finishLaunching(catalog:catalog)
            } catch {
                guard !Task.isCancelled else { return }
                let alert=NSAlert(); alert.messageText=AppIdentity.name; alert.informativeText=error.localizedDescription
                alert.runModal(); NSApp.terminate(nil)
            }
        }
    }
    private func preparePanel() {
        guard popover.contentViewController == nil else { return }
        popover.behavior = .applicationDefined; popover.animates=true; popover.delegate=self
        let hosting=NSHostingController(rootView:PanelView(app:model,onHeightChange: { [weak self] height in
            guard let self else { return }
            let size=NSSize(width:360,height:height)
            if abs(self.popover.contentSize.height-height) > 0.5 { self.popover.contentSize=size }
        }))
        hosting.sizingOptions=[.preferredContentSize]
        popover.contentViewController=hosting
    }
    private func finishLaunching(catalog:ModelCatalog) {
        model=AppModel(catalog:catalog)
        model.widgets.check()
        batteryPublisher.start()
        model.onBatterySnapshot = { [weak self] device, display in self?.batteryPublisher.publish(device:device,display:display,controls:self?.model?.widgetControls) }
        model.onStatusChange = { [weak self] in self?.updateStatus() }
        model.onDeviceConnected = { [weak self] device in self?.announce(device,disconnected:false) }
        model.onDeviceDisconnected = { [weak self] device in self?.announce(device,disconnected:true) }
        model.onPreviewConnectionTip = { [weak self] in self?.previewConnectionTip() }
        model.onOpenAdaptation = { [weak self] device in
            guard let self else { return }
            self.dismissPanel()
            AdaptationWindow.show(device: device, app: self.model)
        }
        connectionToast.onDismiss = { [weak self] in self?.explicitAccess=false; self?.updateStatus() }
        UNUserNotificationCenter.current().delegate=self
        let center=NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName:NSWorkspace.willSleepNotification,object:nil,queue:.main) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.willSleep() }
        })
        observers.append(center.addObserver(forName:NSWorkspace.didWakeNotification,object:nil,queue:.main) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.wake() }
        })
        updateStatus(); model.start()
        model.listeningTools.start(model)
        if showWhenReady { showPanel() }
        #if DEBUG
        // Developer-only native window for visual QA of a menu-bar accessory app.
        if CommandLine.arguments.contains("--window-preview") {
            NSApp.setActivationPolicy(.regular)
            let window=NSWindow(contentRect:NSRect(x:0,y:0,width:360,height:620),styleMask:[.titled,.closable],backing:.buffered,defer:false)
            window.title="BudsBloom · Preview"; window.isReleasedWhenClosed=false
            if CommandLine.arguments.contains("--tip-preview") {
                window.setContentSize(ConnectionTipView.size)
                window.contentViewController=NSHostingController(rootView:ConnectionTipPreviewView(app:model))
            } else {
                window.contentViewController=NSHostingController(rootView:PanelView(app:model,onHeightChange: { [weak window] height in
                    window?.setContentSize(NSSize(width:360,height:height))
                }).background(Color(nsColor:.windowBackgroundColor)))
            }
            previewWindow=window; window.center(); window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps:true)
        }
        if let index=CommandLine.arguments.firstIndex(of:"--diagnose"), index+1 < CommandLine.arguments.count {
            let output=URL(fileURLWithPath:CommandLine.arguments[index+1])
            Task { [weak self] in
                for _ in 0..<40 {
                    try? await Task.sleep(for:.seconds(1))
                    guard let self else { return }
                    if self.model.ready, self.model.state.observedQueries.count >= 7 || self.model.model?.family == .rose { break }
                }
                guard let self else { return }
                try? await Task.sleep(for:.milliseconds(500))
                if CommandLine.arguments.contains("--exercise"), self.model.ready, let session=self.model.session {
                    var checks:[[String:Any]]=[]
                    for mode in [HeyBudsProtocol.NoiseMode.transparency,.deep] {
                        do {
                            let outcome=try await session.setNoise(mode)
                            checks.append(["feature":"noise","requested":mode.rawValue,"outcome":outcome.rawValue,"observed":session.state.noise?.rawValue ?? "unknown"])
                        } catch { checks.append(["feature":"noise","requested":mode.rawValue,"error":error.localizedDescription]) }
                    }
                    if let preset=self.model.presets.first(where:{$0.id != self.model.state.eq}) {
                        do {
                            let outcome=try await session.setEQ(preset.id)
                            checks.append(["feature":"eq","requested":Int(preset.id),"outcome":outcome.rawValue,"observed":session.state.eq.map(Int.init) ?? -1])
                        } catch { checks.append(["feature":"eq","requested":Int(preset.id),"error":error.localizedDescription]) }
                    }
                    do {
                        var snapshot=self.diagnosticSnapshot(); snapshot["checks"]=checks
                        snapshot["note"]="Authorized hardware write/readback checks. No automatic restore requested. Listening, phone synchronization and sleep/wake remain unverified."
                        let data=try JSONSerialization.data(withJSONObject:snapshot,options:[.prettyPrinted,.sortedKeys]); try data.write(to:output,options:.atomic)
                    } catch { self.model.error=error.localizedDescription }
                } else {
                do { let data=try JSONSerialization.data(withJSONObject:self.diagnosticSnapshot(),options:[.prettyPrinted,.sortedKeys]); try data.write(to:output,options:.atomic) }
                catch { self.model.error=error.localizedDescription }
                }
                if let index=CommandLine.arguments.firstIndex(of:"--snapshot"), index+1 < CommandLine.arguments.count {
                    self.snapshot(to:URL(fileURLWithPath:CommandLine.arguments[index+1]))
                }
                if let index=CommandLine.arguments.firstIndex(of:"--tip-snapshot"), index+1 < CommandLine.arguments.count {
                    self.connectionToast.snapshot(to:URL(fileURLWithPath:CommandLine.arguments[index+1]))
                }
                if CommandLine.arguments.contains("--quit-after-check") { NSApp.terminate(nil) }
            }
        }
        #endif
    }
    #if DEBUG
    private func snapshot(to url:URL) {
        guard let view=previewWindow?.contentViewController?.view ?? popover.contentViewController?.view else { return }
        view.layoutSubtreeIfNeeded(); view.displayIfNeeded()
        guard let bitmap=view.bitmapImageRepForCachingDisplay(in:view.bounds) else { return }
        view.cacheDisplay(in:view.bounds,to:bitmap)
        if let data=bitmap.representation(using:.png,properties:[:]) { try? data.write(to:url,options:.atomic) }
    }
    private func diagnosticSnapshot() -> [String:Any] {
        var value=model.diagnosticSnapshot()
        value["statusItemVisible"]=statusItem.isVisible
        value["connectionTipVisible"]=connectionToast.isShown
        value["connectionTipPresentationCount"]=connectionToast.presentationCount
        return value
    }
    #endif
    private func updateStatus() {
        guard let statusItem, let model else { return }
        let connected=model.knownConnectedDevices
        let connectedIDs=Set(connected.map(\.id))
        let tipsEnabled=model.connectionTips && model.phase != "sleeping"
        announcements.removeAll { !tipsEnabled || connectedIDs.contains($0.device.id) == $0.disconnected }
        if connectionToast.isShown, !connectionToast.preview,
           !tipsEnabled || connectionToast.deviceID.map(connectedIDs.contains) == connectionToast.disconnected {
            connectionToast.dismiss(animated:false,notify:false)
        }
        connectionToast.batteryDidChange(in:model)
        showNextAnnouncement()
        let hasConnection = !connected.isEmpty || model.ready
        let visible=ConnectionPresence.showsStatusItem(background:model.backgroundMode,hasConnection:hasConnection,
            explicitAccess:explicitAccess || popover.isShown || connectionToast.isShown)
        if statusItem.isVisible != visible { statusItem.isVisible=visible }
        guard let button=statusItem.button else { return }
        let battery = model.menuBattery && model.ready ? model.batteryDisplay.menuText : ""
        let slots = model.menuBattery && hasConnection ? (model.model?.singleBattery == true ? 1 : 3) : 0
        configureStatusButton(button,connected:hasConnection,battery:battery,slots:slots)
        button.toolTip="BudsBloom · \(model.status)"
        button.setAccessibilityLabel("BudsBloom · \(model.status) " + battery)
        // Explicit local QA mode: expose the real AppKit visibility, without any
        // device identifiers, so hidden/reopen behavior can be verified safely.
        #if DEBUG
        if CommandLine.arguments.contains("--live-diagnose"),
           let index=CommandLine.arguments.firstIndex(of:"--diagnose"), index+1 < CommandLine.arguments.count,
           let data=try? JSONSerialization.data(withJSONObject:diagnosticSnapshot(),options:[.prettyPrinted,.sortedKeys]) {
            try? data.write(to:URL(fileURLWithPath:CommandLine.arguments[index+1]),options:.atomic)
        }
        #endif
    }
    @objc private func togglePanel() {
        if popover.isShown { popover.performClose(nil); return }
        showPanel()
    }
    private func showPanel() {
        guard model != nil else { showWhenReady=true; return }
        showWhenReady=false
        announcements.removeAll()
        explicitAccess=true; updateStatus()
        connectionToast.dismiss(animated:false,notify:false)
        guard !popover.isShown else { return }
        DispatchQueue.main.async { [weak self] in self?.presentPanel() }
    }
    private func presentPanel() {
        guard let button=statusItem.button else { return }
        guard !popover.isShown else { return }
        preparePanel()
        Task { await model.panelOpened() }; model.interactive=true
        popover.animates = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        popover.show(relativeTo:button.bounds,of:button,preferredEdge:.minY)
        popover.contentViewController?.view.window?.makeKey()
        eventMonitor=NSEvent.addGlobalMonitorForEvents(matching:[.leftMouseDown,.rightMouseDown]) { [weak self] _ in self?.popover.performClose(nil) }
        localMonitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] event in
            guard event.keyCode == 53,let self,
                  let panelWindow=self.popover.contentViewController?.view.window,
                  event.window === panelWindow else { return event }
            self.popover.performClose(nil); return nil
        }
    }
    private func dismissPanel() {
        guard popover.isShown else { return }
        // Finish closing the higher-level popover before opening a separate window.
        let animates=popover.animates
        popover.animates=false
        popover.performClose(nil)
        popover.animates=animates
    }
    func popoverDidClose(_ notification:Notification) {
        if let eventMonitor { NSEvent.removeMonitor(eventMonitor) }; eventMonitor=nil
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }; localMonitor=nil
        model.interactive=false; explicitAccess=false; updateStatus()
    }
    func application(_ application:NSApplication, open urls:[URL]) {
        guard urls.count==1,let url=urls.first else { return }
        if url==WidgetSnapshot.panel { showPanel(); return }
        guard let model,let controls=model.widgetControls,
              let action=controls.resolve(url) else {
            batteryPublisher.reload()
            return
        }
        // Widget links are scoped to the current connection. Treat non-system
        // callers as untrusted even if they have read the local status feed.
        if action != .refresh && !isSystemWidgetSender {
            let alert=NSAlert()
            alert.messageText="BudsBloom · \(controls.modelName)"
            let title = action == .off ? "关闭降噪" : action.title
            alert.informativeText="确认操作「" + title + "」？"
            alert.addButton(withTitle:"取消")
            alert.addButton(withTitle:"确认")
            guard alert.runModal() == .alertSecondButtonReturn else { return }
        }
        model.handleWidgetAction(url)
        batteryPublisher.reload()
    }
    private var isSystemWidgetSender:Bool {
        guard let event=NSAppleEventManager.shared().currentAppleEvent,
              let pid=event.attributeDescriptor(forKeyword:AEKeyword(keySenderPIDAttr))?.int32Value,
              let sender=NSRunningApplication(processIdentifier:pid),
              let path=sender.executableURL?.resolvingSymlinksInPath().path,
              path.hasPrefix("/System/Library/") else { return false }
        return ["NotificationCenter","WidgetKit","WidgetConfigurationExtension","Dock","chronod","WidgetRenderer"].contains(sender.executableURL?.lastPathComponent ?? "")
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows:Bool) -> Bool {
        showPanel(); return false
    }
    private var statusAnchor:NSRect? {
        guard statusItem.isVisible, let button=statusItem.button, let window=button.window, window.isVisible else { return nil }
        return window.convertToScreen(button.convert(button.bounds,to:nil))
    }
    private func announce(_ device:DeviceCandidate,disconnected:Bool) {
        guard model.connectionTips, !popover.isShown else { return }
        announcements.append((device,disconnected))
        updateStatus()
    }
    private func showNextAnnouncement() {
        guard !connectionToast.isShown, !popover.isShown, !announcements.isEmpty else { return }
        let event=announcements.removeFirst()
        // The live view fills in battery readings when the control channel receives them.
        connectionToast.show(app:model,device:event.device,preview:false,disconnected:event.disconnected,
                             anchor:statusAnchor,onOpen:{ [weak self] in
            guard let self else { return }
            if self.model.candidates.contains(where:{$0.id == event.device.id}) { self.model.select(event.device.id) }
            self.showPanel()
        })
    }
    private func previewConnectionTip() {
        announcements.removeAll()
        let device=model.knownConnectedDevices.first(where:{$0.id == model.selectedID}) ?? model.knownConnectedDevices.first ?? model.candidate
        connectionToast.show(app:model,device:device.map(model.tipDevice),preview:true,anchor:statusAnchor,onOpen:{ [weak self] in self?.showPanel() })
        popover.performClose(nil); updateStatus()
    }
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        guard let model, model.listeningTools.listening else { return .terminateNow }
        model.listeningTools.finish()
        guard model.operationBusy || model.listeningTools.finishing else { return .terminateNow }
        // Give the control channel a bounded window to restore the original mode.
        Task { @MainActor in
            for _ in 0..<60 {
                if !model.operationBusy && !model.listeningTools.finishing { break }
                try? await Task.sleep(for:.milliseconds(100))
            }
            sender.reply(toApplicationShouldTerminate:true)
        }
        return .terminateLater
    }
    func applicationWillTerminate(_ notification:Notification) {
        launchTask?.cancel()
        connectionToast.dismiss(animated:false,notify:false)
        model?.stop()
        batteryPublisher.stop()
        for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
    }
    nonisolated func userNotificationCenter(_ center:UNUserNotificationCenter,willPresent notification:UNNotification,withCompletionHandler completionHandler:@escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner,.sound])
    }
}
