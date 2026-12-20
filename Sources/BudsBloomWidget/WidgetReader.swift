import Foundation
import Network

enum WidgetReader {
    static func fetch(_ done:@escaping (WidgetSnapshot)->Void) {
        let connection=NWConnection(host:"127.0.0.1",port:NWEndpoint.Port(rawValue:WidgetSnapshot.port)!,using:.tcp)
        let queue=DispatchQueue(label:"BudsBloom.BatteryReader")
        var completed=false
        func finish(_ value:WidgetSnapshot = WidgetSnapshot()) {
            guard !completed else { return }
            completed=true
            connection.cancel()
            done(value.valid(at:.now))
        }
        connection.start(queue:queue)
        connection.receive(minimumIncompleteLength:2048,maximumLength:2048) { data,_,_,_ in
            guard let data, data.count<2048, let snapshot=try? JSONDecoder().decode(WidgetSnapshot.self,from:data)
            else { finish(); return }
            finish(snapshot)
        }
        queue.asyncAfter(deadline:.now()+1.5) { finish() }
    }
}
