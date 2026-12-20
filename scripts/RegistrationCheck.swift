import Foundation

@main struct RegistrationCheck {
    static func main() async {
        typealias State = WidgetRegistration
        let path = "/Applications/With Spaces.app/Contents/PlugIns/BudsBloomBattery.appex"
        let record = "     " + State.identifier + "(0.4.1)\tUUID\tdate\t" + path
        func parse(_ text:String) -> State { State.parse(text,path:path,version:"0.4.1") }
        precondition(parse(record+"\n (1 plug-in)") == .registered)
        precondition(parse("  (no matches)") == .absent)
        precondition(parse("-"+record) == .disabled)
        precondition(parse(record.replacingOccurrences(of:"0.4.1",with:"0.3.0")) == .outdated)
        precondition(parse(record.replacingOccurrences(of:"/Applications",with:"/Volumes")) == .elsewhere)
        guard case .failed = parse("Unexpected output") else { fatalError("Unknown response") }
        let missing = await State.check(app:URL(fileURLWithPath:"/nonexistent.app"),register:false)
        precondition(missing == .missing)
        print("Registration checks passed")
        if CommandLine.arguments.contains("--installed") {
            let result = await State.check(app:URL(fileURLWithPath:"/Applications/BudsBloom.app"),register:CommandLine.arguments.contains("--register"))
            print("Installed:",result)
            if result != .registered { exit(1) }
        }
    }
}
