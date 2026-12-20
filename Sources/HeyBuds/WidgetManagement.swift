import SwiftUI
import WidgetKit
import Observation

@MainActor @Observable final class WidgetManager {
    private(set) var status: WidgetRegistration?
    private(set) var busy = false
    private(set) var registering = false
    private(set) var attempted = false
    var needsAttention: Bool {
        guard let status else { return false }
        return [.absent,.outdated,.elsewhere].contains(status)
    }

    func check(register: Bool = false) {
        guard !busy else { return }
        busy = true
        registering = register
        attempted = false
        let app = Bundle.main.bundleURL
        Task {
            let result = await Task.detached(priority:.utility) {
                await WidgetRegistration.check(app:app,register:register)
            }.value
            status = result
            busy = false
            registering = false
            attempted = register
            if register && result == .registered {
                WidgetCenter.shared.reloadTimelines(ofKind:WidgetSnapshot.kind)
            }
        }
    }
}

struct WidgetManagement: View {
    let manager: WidgetManager
    @ViewState private var help = false

    private var statusText: String {
        if manager.busy { return manager.registering ? L("正在注册…","Registering…") : L("检测中…","Checking…") }
        switch manager.status {
        case .registered: return L("已注册","Registered")
        case .absent: return L("未注册","Not registered")
        case .outdated: return L("版本不符","Version mismatch")
        case .elsewhere: return L("路径不符","Different copy")
        case .disabled: return L("已停用","Disabled")
        case .missing: return L("扩展缺失","Missing extension")
        case .failed: return L("操作失败","Failed")
        case nil: return "—"
        }
    }

    private var action: String {
        switch manager.status {
        case .registered: return L("重新注册小组件","Re-register widget")
        case .elsewhere: return L("修复注册路径","Repair registration")
        case .outdated: return L("更新小组件注册","Update registration")
        case .failed: return L("重试","Retry")
        default: return L("一键注册小组件","Register widget")
        }
    }

    var body: some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Label(L("注册状态","Registration"),systemImage:"rectangle.grid.2x2")
                Spacer()
                if manager.busy { ProgressView().controlSize(.small) }
                else { Circle().fill(manager.status == .registered ? Color.green : Color.orange).frame(width:7,height:7) }
                Text(statusText).font(.caption)
                Button { manager.check() } label: { Image(systemName:"arrow.clockwise") }
                    .buttonStyle(.plain).disabled(manager.busy).help(L("重新检测","Check again"))
                    .accessibilityLabel(L("重新检测","Check again"))
            }
            Divider()
            if manager.status == .missing {
                hint(L("请重新安装包含电池小组件的完整应用。","Reinstall the app with its battery extension."))
            } else if manager.status == .disabled {
                hint(L("系统已停用此扩展，请检查系统设置中的扩展选项。","Check the extension settings in System Settings."))
            } else {
                Button { manager.check(register:true) } label: {
                    Text(action).fontWeight(.medium).frame(maxWidth:.infinity,minHeight:26)
                        .foregroundStyle(Color.black.opacity(0.82))
                        .background(Color(red:0.4,green:0.8,blue:1),in:RoundedRectangle(cornerRadius:8))
                }.buttonStyle(.plain).disabled(manager.busy || manager.status == nil)
                if case .failed(let error) = manager.status {
                    hint(error)
                } else if manager.attempted {
                    hint(manager.status == .registered
                         ? L("已确认注册。图库可能需要一点时间更新。","Registration verified. Gallery updates may take a moment.")
                         : L("未确认注册。请从「应用程序」启动当前版本，稍后重新检测。","Registration unconfirmed. Launch from Applications and check again."))
                }
            }
            DisclosureGroup(L("如何添加桌面小组件","How to add a desktop widget"),
                            isExpanded:$help) {
                hint(L("右键点击桌面 → 编辑小组件 → 搜索 BudsBloom → 选择尺寸添加。若仍找不到，请重新打开图库并检查是否有旧版应用。",
                       "Right-click the desktop → Edit Widgets → search for BudsBloom → choose a size. If missing, reopen the gallery and check for old copies."))
            }.font(.caption)
        }.padding(.vertical,5)
        .onAppear { manager.check() }
        .onChange(of:manager.attempted) { _,done in if done && manager.status == .registered { help = true } }
    }

    private func hint(_ text:String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
    }
}
