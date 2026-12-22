import AppKit
import EllideCore

/// 看门进程。主程序异常退出时把它重新打开；打不开或反复崩溃时，自己动手恢复所有图标。
/// 所以即使直接把Ellide 拖进废纸篓，图标也会回来。
func runGuard(watching pid: pid_t) -> Never {
    for s in [SIGTERM, SIGHUP, SIGINT] { signal(s, SIG_IGN) }
    let q = kqueue()
    var ev = kevent(ident: UInt(pid), filter: Int16(EVFILT_PROC), flags: UInt16(EV_ADD), fflags: NOTE_EXIT, data: 0, udata: nil), out = kevent()
    if kevent(q, &ev, 1, nil, 0, nil) == 0 { while kevent(q, nil, 0, &out, 1, nil) < 0 && errno == EINTR {} }
    Thread.sleep(forTimeInterval: 0.5)
    let journal = Journal(url: Paths.journal)
    guard journal.exists else { exit(0) }

    let record = Paths.support.appendingPathComponent("relaunches.json"), now = Date().timeIntervalSince1970
    var recent = ((try? Data(contentsOf: record)).flatMap { try? JSONDecoder().decode([Double].self, from: $0) } ?? []).filter { now - $0 < 60 }
    if recent.count < 3, FileManager.default.fileExists(atPath: Bundle.main.executablePath ?? "") {
        recent.append(now); try? JSONEncoder().encode(recent).write(to: record, options: .atomic)
        appendLog("guard: app exited unexpectedly, relaunching")
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/open"); p.arguments = ["-g", Bundle.main.bundlePath]
        if (try? p.run()) != nil { p.waitUntilExit(); if p.terminationStatus == 0 { exit(0) } }
    }
    do {
        let c = try SwitchEngine(store: SystemListStore(), journal: journal).restoreAll(fallback: EllideCore.Settings.load(Paths.settings).hidden)
        appendLog("guard: could not relaunch, restored \(c.shown.count) icons"); exit(0)
    } catch { appendLog("guard: restore failed: \(error.localizedDescription)"); exit(1) }
}

@MainActor final class GuardKeeper {
    private var process: Process?, stopping = false, starts = 0
    func start() {
        guard !stopping, starts < 5, let exe = Bundle.main.executableURL else { return }
        starts += 1
        let p = Process(); p.executableURL = exe; p.arguments = ["--guard", String(getpid())]
        p.terminationHandler = { [weak self] _ in DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self?.start() } }
        do { try p.run(); process = p } catch { appendLog("could not start guard: \(error.localizedDescription)") }
    }
    /// 主程序正常退出前调用，避免又被重新打开。
    func stop() { stopping = true; if let p = process, p.isRunning { kill(p.processIdentifier, SIGKILL) } }
}
