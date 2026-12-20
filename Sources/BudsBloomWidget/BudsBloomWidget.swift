import SwiftUI
import WidgetKit

struct BatteryEntry: TimelineEntry {
    let date: Date
    let battery: MacBattery?
    var snapshot = WidgetSnapshot()
}

struct BatteryProvider: TimelineProvider {
    func placeholder(in context: Context) -> BatteryEntry {
        BatteryEntry(date: .now, battery: MacBattery(percent: 80, charging: false, pluggedIn: false))
    }
    private func read(_ completion:@escaping (BatteryEntry)->Void) {
        WidgetReader.fetch { snapshot in
            completion(BatteryEntry(date:.now,battery:.current(),snapshot:snapshot))
        }
    }
    func getSnapshot(in context: Context, completion: @escaping (BatteryEntry) -> Void) {
        read(completion)
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<BatteryEntry>) -> Void) {
        read { entry in
            var entries=[entry]
            if let stamp=entry.snapshot.cells.compactMap(\.historical).first {
                let expiry=stamp.addingTimeInterval(WidgetSnapshot.historyLifetime)
                if expiry>entry.date {
                    entries.append(BatteryEntry(date:expiry,battery:entry.battery,snapshot:entry.snapshot.valid(at:expiry)))
                }
            }
            completion(Timeline(entries:entries,policy:.after(entry.date.addingTimeInterval(900))))
        }
    }
}

private struct Gauge: Identifiable {
    let label:String
    let symbol:String
    let percent:Int?
    let charging:Bool
    var history:Date? = nil
    var id:String { label }
    var value:String { percent.map { "\($0)%" } ?? "—" }
    init(mac:MacBattery?) {
        label=mac == nil ? "Mac":"MacBook"
        symbol=mac == nil ? "desktopcomputer":"laptopcomputer"
        percent=mac?.percent
        charging=mac?.charging ?? false
    }
    init(_ cell:WidgetSnapshot.Cell) {
        switch cell.slot {
        case .left: (label,symbol)=("左耳","airpods.pro.left")
        case .right: (label,symbol)=("右耳","airpods.pro.right")
        case .first: (label,symbol)=("耳机 1","earbuds")
        case .second: (label,symbol)=("耳机 2","earbuds")
        case .headphones: (label,symbol)=("耳机","headphones")
        case .enclosure: (label,symbol)=("充电盒","airpods.pro.chargingcase.wireless.fill")
        }
        percent=cell.percent; charging=cell.charging; history=cell.historical
    }
}

private struct Ring:View {
    let gauge:Gauge
    let size:CGFloat
    var body:some View {
        let width=max(3,size*0.075)
        ZStack {
            Circle().strokeBorder(.secondary.opacity(0.19),lineWidth:width)
            if let n=gauge.percent,n>0 {
                Circle().inset(by:width/2).trim(from:0,to:Double(n)/100)
                    .stroke(n<=20 && !gauge.charging ? Color.red : (gauge.charging ? Color.green : Color.tianyiBlue),
                            style:StrokeStyle(lineWidth:width,lineCap:.round))
                    .rotationEffect(.degrees(-90)).widgetAccentable()
            }
            Image(systemName:gauge.symbol)
                .font(.system(size:size*0.36,weight:.medium))
                .overlay(alignment:.bottomTrailing) {
                    if gauge.charging || gauge.history != nil {
                        Image(systemName:gauge.charging ? "bolt.circle.fill":"clock.fill")
                            .font(.system(size:size*0.27)).symbolRenderingMode(.palette)
                            .foregroundStyle(.white,gauge.charging ? Color.green:Color.gray)
                            .offset(x:size*0.12,y:size*0.10)
                    }
                }
        }.frame(width:size,height:size)
        .opacity(gauge.percent == nil ? 0.48 : gauge.history == nil ? 1:0.7)
        .accessibilityLabel(gauge.label + (gauge.history == nil ? "" : "，历史电量"))
    }
}

struct BatteryView:View {
    let entry:BatteryEntry
    @Environment(\.widgetFamily) private var family
    private var mac:Gauge { Gauge(mac:entry.battery) }
    private var devices:[Gauge] { [mac]+entry.snapshot.cells.map(Gauge.init) }
    private var power:String {
        guard let m=entry.battery else { return "未检测到内置电池" }
        if m.charging { return "正在充电" }
        if m.pluggedIn { return m.percent==100 ? "已充满":"已接入电源" }
        return "使用电池"
    }
    private func tile(_ item:Gauge, small:Bool) -> some View {
        VStack(spacing:small ? 2:5) {
            Ring(gauge:item,size:small ? 39:58)
            Text(item.value).font(.system(size:small ? 12:17,weight:.semibold,design:.rounded))
            if !small { Text(item.label).font(.caption).foregroundStyle(.secondary) }
        }.frame(maxWidth:.infinity).accessibilityElement(children:.combine)
    }
    private var large:some View {
        VStack(alignment:.leading,spacing:0) {
            HStack {
                Label(entry.snapshot.controls?.modelName ?? "电池",systemImage:"battery.100percent").font(.headline)
                Spacer()
                Text(entry.date,style:.time).font(.caption).foregroundStyle(.secondary)
            }
            ForEach(devices) { item in
                Divider().padding(.top,6)
                HStack(spacing:13) {
                    Ring(gauge:item,size:48)
                    VStack(alignment:.leading,spacing:2) {
                        Text(item.label).font(.body.weight(.medium))
                        Group {
                            if item.id==mac.id { Text(power) }
                            else if let stamp=item.history { Text("上次读取 ") + Text(stamp,style:.time) }
                            else if item.percent==nil { Text("暂无读数") }
                            else if item.charging { Text("正在充电") }
                        }.font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(item.value).font(.system(size:22,weight:.semibold,design:.rounded))
                }.frame(maxHeight:.infinity)
            }
        }
    }
    var body:some View {
        Group {
            if family == .systemLarge, let controls=entry.snapshot.controls, controls.interactive {
                VStack(spacing:0) {
                    HStack(spacing:7) {
                        Image(systemName:controls.singleBattery ? "headphones" : "airpods.pro")
                        Text(controls.modelName).font(.headline).truncationMode(.middle)
                        Spacer()
                        Link(destination:WidgetSnapshot.panel) {
                            Label("打开",systemImage:"arrow.up.right").font(.caption.weight(.medium))
                                .padding(.horizontal,9).padding(.vertical,5)
                                .background(.quaternary,in:Capsule())
                        }.buttonStyle(.plain)
                    }
                    Spacer(minLength:5)
                    HStack(spacing:3) { ForEach(devices) { tile($0,small:false) } }
                    Spacer(minLength:6)
                    Divider().padding(.bottom,8)
                    ListeningControls(state:controls)
                }
            } else if devices.count==1 {
                if family == .systemMedium {
                    HStack(spacing:20) {
                        Ring(gauge:mac,size:100)
                        VStack(alignment:.leading,spacing:4) {
                            Text(mac.label).font(.headline)
                            Text(mac.value).font(.system(size:36,weight:.semibold,design:.rounded))
                            Text(power).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength:0)
                    }
                } else {
                    VStack(spacing:family == .systemLarge ? 12:3) {
                        Ring(gauge:mac,size:family == .systemLarge ? 156:75)
                        Text(mac.value).font(.system(size:family == .systemLarge ? 40:24,weight:.semibold,design:.rounded))
                        Text(mac.label).font(.caption).foregroundStyle(.secondary)
                        if family == .systemLarge {
                            Text(power).foregroundStyle(.secondary)
                            Link("打开 BudsBloom ↗",destination:WidgetSnapshot.panel).font(.caption)
                        }
                    }
                }
            } else if family == .systemLarge {
                large
            } else if family == .systemMedium {
                HStack(spacing:4) { ForEach(devices) { tile($0,small:false) } }
            } else {
                VStack(spacing:6) {
                    HStack(spacing:4) { ForEach(devices.prefix(2)) { tile($0,small:true) } }
                    if devices.count>2 {
                        HStack(spacing:4) { ForEach(devices.dropFirst(2)) { tile($0,small:true) } }
                    }
                }
            }
        }.lineLimit(1).minimumScaleFactor(0.75)
        .bloomTint()
        .containerBackground(.background,for:.widget)
    }
}

@main struct BudsBloomBattery: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:WidgetSnapshot.kind,provider:BatteryProvider()) { BatteryView(entry:$0) }
            .configurationDisplayName("BudsBloom 电池")
            .description("查看 Mac 与耳机电量，大号根据耳机能力显示噪声控制和游戏模式。")
            .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
    }
}
