import Foundation
#if canImport(HeyBudsProtocol)
import HeyBudsProtocol
#endif

@main struct WidgetCheck {
    static func main() throws {
        let now=Date()
        var cache=CaseHistory()
        let fresh=cache.cell(device:"a",value:75,charging:true,measured:now,now:now)
        precondition(fresh.percent==75 && fresh.historical==nil && fresh.charging)
        let old=cache.cell(device:"a",value:nil,charging:false,measured:nil,now:now)
        precondition(old.percent==75 && old.historical==now && !old.charging)
        precondition(cache.cell(device:"b",value:nil,charging:false,measured:nil,now:now).percent==nil)
        let snapshot=WidgetSnapshot(cells:[.init(slot:.left,percent:0,charging:false),old])
        let expired=snapshot.valid(at:now.addingTimeInterval(3601))
        precondition(expired.cells[0].percent==0 && expired.cells[1].percent==nil)
        let data=try JSONEncoder().encode(snapshot)
        let copy=try JSONDecoder().decode(WidgetSnapshot.self,from:data)
        precondition(copy==snapshot && WidgetSnapshot().cells.isEmpty)
        let id=UUID()
        for action in WidgetSnapshot.Action.allCases {
            let url=action.link(session:id)
            precondition(WidgetSnapshot.Action.parse(url,for:id)==action)
            precondition(WidgetSnapshot.Action.parse(url,for:UUID())==nil)
            precondition(WidgetSnapshot.Action.parse(URL(string:url.absoluteString+"?extra=1")!,for:id)==nil)
        }
        var live=snapshot
        typealias Action = WidgetSnapshot.Action
        func controls(_ options:[String], game:Bool? = nil, busy:Bool = false) -> WidgetSnapshot.Controls {
            .init(session:id,modelName:"Test",singleBattery:false,options:options,
                  noise:"anc",game:game,busy:busy,failed:false)
        }
        let rose = controls(["off","anc","transparency","windNoise"], game:false)
        precondition(rose.modes == [.off,.anc,.transparency,.windNoise])
        precondition(rose.resolve(Action.windNoise.link(session:id)) == .windNoise)
        precondition(rose.resolve(Action.smart.link(session:id)) == nil)
        precondition(rose.resolve(Action.gameOn.link(session:id)) == .gameOn)
        precondition(rose.resolve(Action.gameOff.link(session:id)) == nil)
        precondition(!controls([]).interactive && controls([],game:true).interactive)
        precondition(controls([],game:true).resolve(Action.gameOff.link(session:id)) == .gameOff)
        precondition(controls(["off","off","gameOn"]).modes == [.off])
        precondition(controls(["off"]).resolve(Action.gameOn.link(session:id)) == nil)
        precondition(controls(["off"]).resolve(Action.off.link(session:UUID())) == nil)
        precondition(controls(["off"],busy:true).resolve(Action.off.link(session:id)) == nil)
        #if canImport(HeyBudsProtocol)
        let catalog = try ModelCatalog()
        var layouts = [Int:Int]()
        for model in catalog.models {
            let options = model.noiseOptions.map { $0.mode.rawValue }
            let test = controls(options)
            precondition(Set(test.modes.map(\.rawValue)) == Set(options))
            if model.id == RoseMK2.id { precondition(test.modes == rose.modes) }
            for mode in Action.noiseModes {
                let allowed = options.contains(mode.rawValue) && mode.rawValue != test.noise
                precondition((test.resolve(mode.link(session:id)) != nil) == allowed)
            }
            layouts[test.modes.count,default:0] += 1
        }
        print("Catalog option counts:",layouts)
        #endif
        live.controls = rose
        let decoded=try JSONDecoder().decode(WidgetSnapshot.self,from:JSONEncoder().encode(live))
        precondition(decoded.valid(at:now)==live)
        precondition(WidgetSnapshot.Action.parse(WidgetSnapshot.panel,for:id)==nil)
        print("Widget control links, state, snapshot and history checks passed")
    }
}
