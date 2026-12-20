import Foundation

enum WidgetRegistration: Equatable, Sendable {
    case registered, absent, outdated, elsewhere, missing, disabled, failed(String)
    static let identifier = "local.budsbloom.app.battery"

    static func parse(_ text: String, path: String, version: String) -> Self {
        let lines = text.split(whereSeparator: \.isNewline)
        let prefix = identifier + "("
        var result: Self = .failed("pluginkit: " + String(text.prefix(160)))
        for line in lines {
            let row = line.trimmingCharacters(in: .whitespaces)
            if row == "(no matches)" { return .absent }
            guard let start = row.range(of: prefix),
                  let end = row[start.upperBound...].firstIndex(of: ")"),
                  let location = row.split(separator: "\t").last, location.hasPrefix("/") else { continue }
            if row.hasPrefix("-") { return .disabled }
            if row.hasPrefix("=") || URL(fileURLWithPath:String(location)).resolvingSymlinksInPath().path != URL(fileURLWithPath:path).resolvingSymlinksInPath().path {
                if result != .outdated { result = .elsewhere }
                continue
            }
            if row[start.upperBound..<end] == version { return .registered }
            result = .outdated
        }
        return result
    }

    // Run only on a background worker. No shell, elevated permissions or global resets.
    private static func run(_ arguments: [String]) throws -> String {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath:"/usr/bin/pluginkit")
        process.arguments = arguments
        process.environment = ProcessInfo.processInfo.environment.merging(["LC_ALL":"C"]) { _,new in new }
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline:.now()+5,execute:timeout)
        defer { timeout.cancel() }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let text = String(decoding:data,as:UTF8.self).trimmingCharacters(in:.whitespacesAndNewlines)
        guard process.terminationStatus == 0 else {
            throw NSError(domain:"pluginkit",code:Int(process.terminationStatus),
                          userInfo:[NSLocalizedDescriptionKey:"pluginkit (\(process.terminationStatus)) " + String(text.prefix(160))])
        }
        return text
    }

    static func check(app: URL, register: Bool) async -> Self {
        let ext = app.appendingPathComponent("Contents/PlugIns/BudsBloomBattery.appex")
        guard let bundle = Bundle(url:ext), bundle.bundleIdentifier == identifier,
              let executable = bundle.executableURL, FileManager.default.isExecutableFile(atPath:executable.path),
              let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String else { return .missing }
        func query() throws -> Self {
            let text = try run(["-m","-v","-p","com.apple.widgetkit-extension","-i",identifier])
            return parse(text,path:ext.path,version:version)
        }
        do {
            var status = try query()
            guard register, status != .disabled else { return status }
            if case .failed = status { return status }
            _ = try run(["-a",ext.path])
            for delay in [200,500,1000] {
                try await Task.sleep(for:.milliseconds(delay))
                status = try query()
                if status == .registered || status == .disabled { break }
            }
            return status
        } catch { return .failed(error.localizedDescription) }
    }
}
