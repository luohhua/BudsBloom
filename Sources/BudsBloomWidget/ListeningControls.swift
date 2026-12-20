import SwiftUI
import WidgetKit

struct ListeningControls: View {
    let state:WidgetSnapshot.Controls
    @Environment(\.widgetRenderingMode) private var rendering
    private typealias Action = WidgetSnapshot.Action
    private func symbol(_ mode:Action) -> String {
        switch mode {
        case .off: return "circle.dashed"
        case .transparency: return "ear"
        case .windNoise: return "wind"
        case .adaptive,.smart: return "sparkles"
        case .light: return "speaker.wave.1"
        case .medium: return "speaker.wave.2"
        case .deep: return "speaker.wave.3"
        default: return "waveform"
        }
    }

    private func row(_ modes:[Action], compact:Bool) -> some View {
        HStack(spacing:4) {
            ForEach(modes,id: \.self) { action in
                let selected = state.noise == action.rawValue
                control(action,available:!selected) {
                    VStack(spacing:5) {
                        if !compact {
                            Image(systemName:symbol(action)).font(.system(size:19,weight:.medium))
                                .foregroundStyle(selected && rendering == .fullColor ? Color.onTianyiBlue:Color.primary)
                                .frame(width:41,height:41)
                                .background(selected ? Color.tianyiBlue:Color.secondary.opacity(0.13),in:Circle())
                                .overlay { if selected && rendering != .fullColor { Circle().stroke(.primary,lineWidth:2) } }
                        }
                        Text(action.title).font(.system(size:11,weight:selected ? .bold:.regular))
                            .frame(maxWidth:.infinity,minHeight:compact ? 26 : 14)
                            .foregroundStyle(compact && selected && rendering == .fullColor ? Color.onTianyiBlue:Color.primary)
                            .background(compact ? (selected ? Color.tianyiBlue : Color.secondary.opacity(0.13)) : Color.clear,in:Capsule())
                            .overlay { if compact && selected && rendering != .fullColor { Capsule().stroke(.primary,lineWidth:2) } }
                    }.frame(maxWidth:.infinity)
                }.accessibilityLabel(action.title).accessibilityValue(selected ? "已选中":"")
            }
        }
    }

    @ViewBuilder private func control<Content:View>(_ action:Action, available:Bool=true,
                                                    @ViewBuilder label:()->Content) -> some View {
        if state.busy || !available {
            label().opacity(state.busy ? 0.56 : 1)
        } else {
            Link(destination:action.link(session:state.session)) { label().contentShape(Rectangle()) }
                .buttonStyle(.plain)
        }
    }

    var body: some View {
        VStack(spacing:10) {
            HStack {
                Text(state.modes.isEmpty ? "耳机控制" : "噪声控制").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                Spacer()
                if state.busy { Label("正在确认",systemImage:"hourglass").font(.caption) }
                else if state.failed { Text("未确认，请刷新").font(.caption).foregroundStyle(.orange) }
            }
            if state.modes.count > 4 {
                let split = (state.modes.count + 1) / 2
                VStack(spacing:6) {
                    row(Array(state.modes.prefix(split)),compact:true)
                    row(Array(state.modes.dropFirst(split)),compact:true)
                }
            } else if !state.modes.isEmpty {
                row(state.modes,compact:false)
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
                                .background(game ? Color.tianyiBlue:Color.secondary.opacity(0.35),in:Capsule())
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
