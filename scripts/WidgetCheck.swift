import Foundation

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
        live.controls = .init(session:id,noise:"anc",game:false,busy:false,failed:false)
        let decoded=try JSONDecoder().decode(WidgetSnapshot.self,from:JSONEncoder().encode(live))
        precondition(decoded.valid(at:now)==live)
        precondition(WidgetSnapshot.Action.parse(WidgetSnapshot.panel,for:id)==nil)
        print("Widget control links, state, snapshot and history checks passed")
    }
}
