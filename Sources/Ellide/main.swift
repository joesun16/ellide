import AppKit
import EllideCore

let arguments = CommandLine.arguments
if let i = arguments.firstIndex(of: "--guard"), i + 1 < arguments.count, let pid = pid_t(arguments[i + 1]) { runGuard(watching: pid) }

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated {
    #if DEBUG
    if let d = Lab.demoDelegate(arguments) { return d }
    Lab.runIfAsked(arguments)
    #endif
    return AppDelegate(model: Model())
}
app.delegate = delegate
app.run()
