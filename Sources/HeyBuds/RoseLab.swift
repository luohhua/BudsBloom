import SwiftUI
import AppKit
import HeyBudsBluetooth
import HeyBudsProtocol

struct RoseLab: View {
    @Bindable var app: AppModel
    @ViewState private var expanded = false
    @ViewState private var right = false
    @ViewState private var sound: NSSound?
    @ViewState private var message = ""
    @ViewState private var previous: (UInt8,UInt8,UInt8)?

    private var report: RoseReport? { _ = app.state; return app.session?.roseReport }
    private var labels: [UInt8:String] {
        [0:L("无操作","None"),1:L("播放 / 暂停","Play / pause"),2:L("上一曲","Previous"),
         3:L("下一曲","Next"),8:L("切换降噪","Noise modes")]
    }
    private var names:[String] { [L("单击","Tap"),L("双击","Double tap"),L("三击","Triple tap"),L("长按","Hold")] }
    private func change(_ key:UInt8, _ old:UInt8, _ new:UInt8) {
        guard let session = app.session, let title = labels[new], old != new else { return }
        let prompt = NSAlert()
        prompt.messageText = (key > 16 ? L("右耳","Right ") : L("左耳","Left ")) + names[Int(key & 15)-1] + " → " + title
        prompt.informativeText = L("实验性写入，依据同系列协议，尚未在 MK2 上验证。可能需要官方 App 恢复。请先记下原设置。","Experimental write inferred from a related model. Note the original setting. Recovery may require the vendor app.")
        prompt.addButton(withTitle:L("取消","Cancel"))
        prompt.addButton(withTitle:L("尝试修改","Try change"))
        guard prompt.runModal() == .alertSecondButtonReturn, app.session === session else { return }
        previous = (key,old,new)
        app.perform { try await $0.changeRoseGesture(key:key,from:old,to:new) }
    }

    private func locate() {
        guard let route=app.candidate?.audioRoute else { return }
        let prompt=NSAlert()
        prompt.messageText=L("请先摘下两只耳机","Remove both earbuds first")
        prompt.informativeText=L("通过 Mac 向已连接的耳机播放一次短提示音，不修改系统音量。","Play one short sound over Bluetooth without changing system volume.")
        prompt.addButton(withTitle:L("取消","Cancel"))
        prompt.addButton(withTitle:L("已摘下，播放","Play now"))
        guard prompt.runModal() == .alertSecondButtonReturn else { return }
        guard app.ready, app.candidate?.audioRoute == route, SystemAudio.level(route) != nil,
              let tone=NSSound(contentsOfFile:"/System/Library/Sounds/Glass.aiff",byReference:false) else {
            message=L("耳机音频输出不可用","Headphone output unavailable"); return
        }
        sound?.stop()
        tone.playbackDeviceIdentifier=route.uid
        tone.volume=0.25
        sound=tone
        message = tone.playbackDeviceIdentifier == route.uid && tone.play() ? "" : L("播放失败","Playback failed")
    }

    var body:some View {
        DisclosureGroup("MK2 · " + L("实验室","Lab"),isExpanded:$expanded) {
            VStack(alignment:.leading,spacing:10) {
                Picker(L("触控","Gestures"),selection:$right) {
                    Text(L("左耳","Left")).tag(false)
                    Text(L("右耳","Right")).tag(true)
                }.pickerStyle(.segmented)
                ForEach(0..<4,id:\.self) { i in
                    let key=UInt8(i+1+(right ? 16:0))
                    let old=report?.gestures[key]
                    HStack {
                        Text(names[i])
                        Spacer()
                        Menu(old.flatMap { labels[$0] } ?? L("未知","Unknown")) {
                            ForEach(RoseMK2.actions,id:\.self) { value in
                                Button(labels[value] ?? "—") { if let old { change(key,old,value) } }.disabled(old==value)
                            }
                        }.frame(width:154).disabled(old.flatMap { labels[$0] } == nil)
                    }
                }
                Text(L("手势为推测映射，修改前需确认。","Inferred mappings. Changes require confirmation.")).font(.caption).foregroundStyle(.secondary)
                if let (k,old,new)=previous,report?.gestures[k]==new {
                    Button(L("撤销上次修改","Undo last change")) { change(k,new,old) }
                }
                Divider()
                Button(L("查找耳机 · 播放短提示音","Find earbuds · play tone")) { locate() }
                    .disabled(app.candidate?.audioRoute == nil)
                if !message.isEmpty { Text(message).foregroundStyle(.orange) }
            }.padding(.top,8).disabled(app.operationBusy)
        }
        .onDisappear { sound?.stop() }
    }
}
