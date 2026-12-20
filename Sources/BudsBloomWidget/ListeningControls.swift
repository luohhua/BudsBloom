import SwiftUI
import WidgetKit

struct ListeningControls: View {
    let state:WidgetSnapshot.Controls
    @Environment(\.widgetRenderingMode) private var rendering
    private typealias Action = WidgetSnapshot.Action
    private let modes:[(Action,String,String)] = [
        (.off,"关闭","circle.dashed"),(.anc,"降噪","waveform"),
        (.transparency,"通透","ear"),(.windNoise,"抗风噪","wind")
    ]

    @ViewBuilder private func control<Content:View>(_ action:Action, available:Bool=true,
                                                    @ViewBuilder label:()->Content) -> some View {
        if state.busy || !available {
            label().opacity(0.56)
        } else {
            Link(destination:action.link(session:state.session)) { label().contentShape(Rectangle()) }
                .buttonStyle(.plain)
        }
    }

    var body: some View {
        VStack(spacing:10) {
            HStack {
                Text("噪声控制").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                Spacer()
                if state.busy { Label("正在确认",systemImage:"hourglass").font(.caption) }
                else if state.failed { Text("未确认，请刷新").font(.caption).foregroundStyle(.orange) }
            }
            HStack(spacing:4) {
                ForEach(modes,id:\.0) { action,title,icon in
                    let selected = state.noise == action.rawValue
                    control(action,available:state.noise != nil) {
                        VStack(spacing:5) {
                            Image(systemName:icon).font(.system(size:19,weight:.medium))
                                .foregroundStyle(selected && rendering == .fullColor ? Color.white:Color.primary)
                                .frame(width:41,height:41)
                                .background(selected ? Color.blue:Color.secondary.opacity(0.13),in:Circle())
                                .overlay { if selected && rendering != .fullColor { Circle().stroke(.primary,lineWidth:2) } }
                            Text(title).font(.system(size:11,weight:selected ? .bold:.regular))
                        }.frame(maxWidth:.infinity)
                    }
                    .accessibilityLabel(title).accessibilityValue(selected ? "已选中":"")
                }
            }
            Divider()
            HStack(spacing:10) {
                if let game=state.game {
                    control(game ? .gameOff:.gameOn) {
                        HStack(spacing:7) {
                            Image(systemName:"gamecontroller.fill")
                            Text("游戏模式").font(.subheadline)
                            Spacer()
                            Circle().fill(.white).frame(width:16,height:16).padding(2)
                                .frame(width:34,alignment:game ? .trailing:.leading)
                                .background(game ? Color.green:Color.secondary.opacity(0.35),in:Capsule())
                        }.frame(height:34)
                    }.accessibilityLabel("游戏模式").accessibilityValue(game ? "开":"关")
                }
                Spacer(minLength:0)
                control(.refresh) { Image(systemName:"arrow.clockwise").frame(width:34,height:34) }
                    .accessibilityLabel("刷新耳机状态")
            }
        }
    }
}
