import AppKit
import ServiceManagement

// MARK: - Model

struct Health {
    var reachable = false
    var ok = false
    var version: String?
    var message = "unreachable"
}

enum OverallStatus {
    case checking, healthy, degraded, down

    var label: String {
        switch self {
        case .checking: return "Checking…"
        case .healthy: return "Running"
        case .degraded: return "Degraded"
        case .down: return "Stopped"
        }
    }

    var color: NSColor {
        switch self {
        case .checking: return .secondaryLabelColor
        case .healthy: return .systemGreen
        case .degraded: return .systemOrange
        case .down: return .systemRed
        }
    }
}

struct Snapshot {
    var gateway = Health()
    var webapp = Health()
    var launchdRunning: Bool?
    var profiles: [String] = []
    var checkedAt: Date?

    var overall: OverallStatus {
        guard checkedAt != nil else { return .checking }
        if gateway.ok && webapp.ok && launchdRunning != false { return .healthy }
        if gateway.ok || webapp.ok || launchdRunning == true { return .degraded }
        return .down
    }
}

// MARK: - Status icon

enum StatusIcon {
    /// Draws a monochrome "H" mark plus a colored status badge. The mark follows
    /// the menu bar appearance (white on dark, black on light); the badge shows
    /// online (filled green), degraded (filled orange), offline (red with slash),
    /// or checking (gray ring).
    static func makeImage(for overall: OverallStatus, appearance: NSAppearance, pointSize: NSSize = NSSize(width: 19, height: 18), scale: CGFloat = 2) -> NSImage? {
        let pixelWidth = max(1, Int(pointSize.width * scale))
        let pixelHeight = max(1, Int(pointSize.height * scale))
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelWidth,
            pixelsHigh: pixelHeight,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }
        rep.size = pointSize
        guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.shouldAntialias = true

        let sx = pointSize.width / 19.0
        let sy = pointSize.height / 18.0
        let transform = NSAffineTransform()
        transform.scaleX(by: sx, yBy: sy)
        transform.concat()

        let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let glyphColor: NSColor = isDark ? .white : .black

        // Stylized H monogram (rounded bars).
        glyphColor.setFill()
        for bar in [
            NSRect(x: 1.8, y: 3.8, width: 2.7, height: 11.0),
            NSRect(x: 8.3, y: 3.8, width: 2.7, height: 11.0),
            NSRect(x: 3.0, y: 8.1, width: 6.8, height: 2.4),
        ] {
            NSBezierPath(roundedRect: bar, xRadius: 1.2, yRadius: 1.2).fill()
        }

        // Status badge.
        let center = NSPoint(x: 14.4, y: 4.5)
        let radius: CGFloat = 3.1
        let dotRect = NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)

        switch overall {
        case .checking:
            let ring = NSBezierPath(ovalIn: dotRect.insetBy(dx: 0.9, dy: 0.9))
            ring.lineWidth = 1.8
            NSColor.secondaryLabelColor.setStroke()
            ring.stroke()
        case .healthy, .degraded:
            overall.color.setFill()
            NSBezierPath(ovalIn: dotRect).fill()
        case .down:
            overall.color.setFill()
            NSBezierPath(ovalIn: dotRect).fill()
            let slash = NSBezierPath()
            slash.move(to: NSPoint(x: center.x - 2.2, y: center.y - 2.2))
            slash.line(to: NSPoint(x: center.x + 2.2, y: center.y + 2.2))
            slash.lineWidth = 1.4
            slash.lineCapStyle = .round
            glyphColor.setStroke()
            slash.stroke()
        }

        NSGraphicsContext.restoreGraphicsState()

        let image = NSImage(size: pointSize)
        image.addRepresentation(rep)
        image.isTemplate = false
        return image
    }

    static func renderPreview(to path: String) -> Bool {
        let width: CGFloat = 1180
        let height: CGFloat = 360
        let canvas = NSImage(size: NSSize(width: width, height: height))
        canvas.lockFocus()

        let bg = NSGradient(colors: [
            NSColor(calibratedRed: 0.07, green: 0.08, blue: 0.13, alpha: 1.0),
            NSColor(calibratedRed: 0.10, green: 0.12, blue: 0.20, alpha: 1.0),
        ])!
        bg.draw(in: NSRect(x: 0, y: 0, width: width, height: height), angle: -90)

        func drawText(_ string: String, in rect: NSRect, font: NSFont, color: NSColor) {
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
            (string as NSString).draw(in: rect, withAttributes: attrs)
        }

        drawText("Hermes Menu Bar — status states", in: NSRect(x: 0, y: 312, width: width, height: 32), font: .systemFont(ofSize: 22, weight: .bold), color: .white)

        let dark = NSAppearance(named: .darkAqua) ?? NSAppearance.currentDrawing()
        let states: [(overall: OverallStatus, title: String, subtitle: String, meaning: String)] = [
            (.healthy, "Online", "healthy", "Gateway + Webapp up, launchd running"),
            (.degraded, "Degraded", "partial", "Some component down or no launchd job"),
            (.down, "Offline", "stopped", "Gateway, Webapp and launchd down"),
            (.checking, "Checking", "starting", "First probe still in flight"),
        ]
        let cardWidth: CGFloat = 265
        let cardHeight: CGFloat = 235
        let gap: CGFloat = 18
        let startX: CGFloat = (width - (cardWidth * 4 + gap * 3)) / 2
        let cardY: CGFloat = 52

        for (index, state) in states.enumerated() {
            let x = startX + CGFloat(index) * (cardWidth + gap)
            let cardRect = NSRect(x: x, y: cardY, width: cardWidth, height: cardHeight)
            let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: 18, yRadius: 18)
            NSColor(calibratedWhite: 1.0, alpha: 0.06).setFill()
            cardPath.fill()
            NSColor(calibratedWhite: 1.0, alpha: 0.12).setStroke()
            cardPath.lineWidth = 1
            cardPath.stroke()

            if let icon = makeImage(for: state.overall, appearance: dark, pointSize: NSSize(width: 84, height: 80), scale: 2) {
                let iconRect = NSRect(x: x + (cardWidth - icon.size.width) / 2, y: cardY + 122, width: icon.size.width, height: icon.size.height)
                icon.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1.0)
            }

            drawText(state.title, in: NSRect(x: x, y: cardY + 78, width: cardWidth, height: 26), font: .systemFont(ofSize: 19, weight: .semibold), color: state.overall.color)
            drawText(state.subtitle, in: NSRect(x: x, y: cardY + 56, width: cardWidth, height: 20), font: .systemFont(ofSize: 13, weight: .medium), color: .secondaryLabelColor)
            drawText(state.meaning, in: NSRect(x: x + 14, y: cardY + 14, width: cardWidth - 28, height: 38), font: .systemFont(ofSize: 12), color: NSColor(calibratedWhite: 0.82, alpha: 1.0))
        }

        drawText("H monogram + status badge; exact glyphs and colors used in the menu bar (shown enlarged).", in: NSRect(x: 0, y: 18, width: width, height: 22), font: .systemFont(ofSize: 12), color: .secondaryLabelColor)

        canvas.unlockFocus()
        guard let tiff = canvas.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return false }
        do {
            try png.write(to: URL(fileURLWithPath: path))
            return true
        } catch {
            return false
        }
    }
}

final class LockedBox<T> {
    private let lock = NSLock()
    private var stored: T
    init(_ value: T) { stored = value }
    var value: T {
        get { lock.lock(); defer { lock.unlock() }; return stored }
        set { lock.lock(); stored = newValue; lock.unlock() }
    }
    func mutate(_ body: (inout T) -> Void) {
        lock.lock()
        body(&stored)
        lock.unlock()
    }
}

// MARK: - Probes

enum HermesProbe {
    static let home: URL = {
        if let custom = ProcessInfo.processInfo.environment["HERMES_HOME"], !custom.isEmpty {
            return URL(fileURLWithPath: (custom as NSString).expandingTildeInPath)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".hermes")
    }()

    static let apiBase: URL = {
        if let custom = ProcessInfo.processInfo.environment["HERMES_MENUBAR_API_URL"], let url = URL(string: custom) {
            return url
        }
        return URL(string: "http://127.0.0.1:8642")!
    }()

    static let webappBase: URL = {
        if let custom = ProcessInfo.processInfo.environment["HERMES_MENUBAR_WEBAPP_URL"], let url = URL(string: custom) {
            return url
        }
        return URL(string: "http://127.0.0.1:9120")!
    }()

    static var gatewayHealthURL: URL { apiBase.appendingPathComponent("health") }
    static var webappHealthURL: URL { webappBase.appendingPathComponent("api/health") }

    static var launchdLabel: String {
        let custom = ProcessInfo.processInfo.environment["HERMES_MENUBAR_LAUNCHD_LABEL"]
        return (custom?.isEmpty == false) ? custom! : "ai.hermes.gateway"
    }

    static func snapshot() -> Snapshot {
        let box = LockedBox(Snapshot())
        let group = DispatchGroup()

        group.enter()
        DispatchQueue.global(qos: .utility).async {
            let health = probe(url: gatewayHealthURL, okKey: "status", okValue: "ok")
            box.mutate { $0.gateway = health }
            group.leave()
        }

        group.enter()
        DispatchQueue.global(qos: .utility).async {
            let health = probe(url: webappHealthURL, okKey: "ok", okValue: nil)
            box.mutate { $0.webapp = health }
            group.leave()
        }

        group.enter()
        DispatchQueue.global(qos: .utility).async {
            let running = launchdRunning()
            box.mutate { $0.launchdRunning = running }
            group.leave()
        }

        let profiles = profileNames()
        _ = group.wait(timeout: .now() + 3.0)

        var result = box.value
        result.profiles = profiles
        result.checkedAt = Date()
        return result
    }

    static func probe(url: URL, okKey: String, okValue: String?) -> Health {
        let box = LockedBox(Health())
        let group = DispatchGroup()
        group.enter()
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 1.5)
        request.setValue("HermesMenuBar/0.1", forHTTPHeaderField: "User-Agent")
        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            var health = Health()
            if let http = response as? HTTPURLResponse {
                health.reachable = true
                health.message = "HTTP \(http.statusCode)"
                if http.statusCode == 200,
                   let data = data,
                   let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let okValue = okValue {
                        health.ok = (object[okKey] as? String) == okValue
                    } else {
                        health.ok = (object[okKey] as? Bool) ?? false
                    }
                    health.version = object["version"] as? String
                }
            } else {
                health.message = error?.localizedDescription ?? "unreachable"
            }
            box.value = health
            group.leave()
        }
        task.resume()
        _ = group.wait(timeout: .now() + 2.0)
        return box.value
    }

    static func launchdRunning() -> Bool? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = ["print", "gui/\(getuid())/\(launchdLabel)"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
        } catch {
            return nil
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return false }
        let output = String(data: data, encoding: .utf8) ?? ""
        return output.contains("state = running")
    }

    static func profileNames() -> [String] {
        let fileManager = FileManager.default
        var names: [String] = []
        if fileManager.fileExists(atPath: home.appendingPathComponent("config.yaml").path) {
            names.append("default")
        }
        let profilesDir = home.appendingPathComponent("profiles")
        if let dirs = try? fileManager.contentsOfDirectory(at: profilesDir, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
            for dir in dirs {
                if (try? dir.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
                    names.append(dir.lastPathComponent)
                }
            }
        }
        return names.sorted()
    }

    static func hermesExecutable() -> String? {
        let homePath = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            "\(homePath)/.local/bin/hermes",
            "/opt/homebrew/bin/hermes",
            "/usr/local/bin/hermes",
        ]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// Mint a one-use sign-in link via `hermes webapp --no-open` so the browser tab
    /// gets the tab-scoped credential Hermes Webapp requires (bare `/` shows sign-in).
    static func webappLaunchURL() -> URL? {
        guard let executable = hermesExecutable() else { return nil }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = ["webapp", "--no-open"]
        var env = ProcessInfo.processInfo.environment
        let homePath = FileManager.default.homeDirectoryForCurrentUser.path
        env["HOME"] = homePath
        env["PATH"] = "\(homePath)/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:" + (env["PATH"] ?? "")
        process.environment = env
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
        } catch {
            return nil
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        let output = String(data: data, encoding: .utf8) ?? ""
        for line in output.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if let range = trimmed.range(of: "http://"), trimmed.contains("/webapp/launch#ticket=") || trimmed.contains("/webapp/launch?ticket=") {
                if let url = URL(string: String(trimmed[range.lowerBound...])) {
                    return url
                }
            }
            if trimmed.hasPrefix("http"), let url = URL(string: trimmed), url.absoluteString.contains("/webapp/launch") {
                return url
            }
        }
        return nil
    }

    static func restartGateway(completion: @escaping (Bool, String) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            if let executable = hermesExecutable() {
                process.executableURL = URL(fileURLWithPath: executable)
                process.arguments = ["gateway", "restart"]
                var env = ProcessInfo.processInfo.environment
                let homePath = FileManager.default.homeDirectoryForCurrentUser.path
                env["HOME"] = homePath
                env["PATH"] = "\(homePath)/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:" + (env["PATH"] ?? "")
                process.environment = env
            } else {
                process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
                process.arguments = ["kickstart", "-k", "gui/\(getuid())/\(launchdLabel)"]
            }
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            do {
                try process.run()
            } catch {
                DispatchQueue.main.async { completion(false, error.localizedDescription) }
                return
            }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            let output = (String(data: data, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async {
                completion(process.terminationStatus == 0, output)
            }
        }
    }

    static func printCheck(asJSON: Bool) -> Int32 {
        let snap = snapshot()
        if asJSON {
            let payload: [String: Any] = [
                "overall": snap.overall.label.lowercased(),
                "gateway": [
                    "ok": snap.gateway.ok,
                    "reachable": snap.gateway.reachable,
                    "version": snap.gateway.version ?? NSNull(),
                    "message": snap.gateway.message,
                    "url": gatewayHealthURL.absoluteString,
                ] as [String: Any],
                "webapp": [
                    "ok": snap.webapp.ok,
                    "reachable": snap.webapp.reachable,
                    "version": snap.webapp.version ?? NSNull(),
                    "message": snap.webapp.message,
                    "url": webappHealthURL.absoluteString,
                ] as [String: Any],
                "launchd": [
                    "label": launchdLabel,
                    "running": snap.launchdRunning ?? NSNull(),
                ] as [String: Any],
                "profiles": snap.profiles,
            ]
            if let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]),
               let text = String(data: data, encoding: .utf8) {
                print(text)
            }
        } else {
            print("overall: \(snap.overall.label.lowercased())")
            print("gateway: \(snap.gateway.ok ? "ok" : "down") (\(snap.gateway.message))\(snap.gateway.version.map { " version=" + $0 } ?? "") url=\(gatewayHealthURL.absoluteString)")
            print("webapp: \(snap.webapp.ok ? "ok" : "down") (\(snap.webapp.message))\(snap.webapp.version.map { " version=" + $0 } ?? "") url=\(webappHealthURL.absoluteString)")
            print("launchd: \(snap.launchdRunning.map { $0 ? "running" : "not running" } ?? "unknown") (\(launchdLabel))")
            print("profiles: \(snap.profiles.count) (\(snap.profiles.joined(separator: ", ")))")
        }
        return snap.gateway.ok ? 0 : 1
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let menu = NSMenu()
    private var snapshot = Snapshot()
    private var timer: Timer?
    private var isRefreshing = false
    private var isRestarting = false
    private var lastActionMessage: String?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        menu.delegate = self
        statusItem.menu = menu
        updateStatusItem()
        refresh()
        let timer = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
    }

    private func refresh(completion: (() -> Void)? = nil) {
        if isRefreshing {
            completion?()
            return
        }
        isRefreshing = true
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let fresh = HermesProbe.snapshot()
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.snapshot = fresh
                self.isRefreshing = false
                self.updateStatusItem()
                completion?()
            }
        }
    }

    private func updateStatusItem() {
        let overall = snapshot.overall
        statusItem.button?.image = icon(for: overall)
        let gatewayText = snapshot.gateway.ok ? "running" : "down"
        let webappText = snapshot.webapp.ok ? "running" : "down"
        statusItem.button?.toolTip = "Hermes: \(overall.label) — Gateway \(gatewayText), Webapp \(webappText)"
    }

    private func icon(for overall: OverallStatus) -> NSImage? {
        let appearance = statusItem?.button?.effectiveAppearance ?? NSApp.effectiveAppearance
        return StatusIcon.makeImage(for: overall, appearance: appearance)
    }

    func menuWillOpen(_ menu: NSMenu) {
        rebuildMenu()
        refresh()
    }

    private func healthyText(_ health: Health, label: String) -> String {
        if health.ok {
            let version = health.version.map { " v\($0)" } ?? ""
            return "\(label): running\(version)"
        }
        if health.reachable {
            return "\(label): unhealthy (\(health.message))"
        }
        return "\(label): down"
    }

    private func addStatusItem(_ text: String, color: NSColor? = nil) {
        let item = NSMenuItem()
        item.isEnabled = false
        if let color = color {
            item.attributedTitle = NSAttributedString(string: text, attributes: [
                .foregroundColor: color,
                .font: NSFont.menuFont(ofSize: 0),
            ])
        } else {
            item.title = text
        }
        menu.addItem(item)
    }

    private func addAction(_ title: String, action: Selector, key: String = "") {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
    }

    private func rebuildMenu() {
        menu.removeAllItems()

        let overall = snapshot.overall
        addStatusItem("Hermes — \(overall.label)", color: overall.color)
        menu.addItem(.separator())

        addStatusItem(healthyText(snapshot.gateway, label: "Gateway API"), color: snapshot.gateway.ok ? .systemGreen : .systemRed)
        addStatusItem(healthyText(snapshot.webapp, label: "Webapp"), color: snapshot.webapp.ok ? .systemGreen : .systemRed)
        if let running = snapshot.launchdRunning {
            addStatusItem("launchd: \(running ? "running" : "not running")", color: running ? .systemGreen : .systemOrange)
        } else {
            addStatusItem("launchd: unknown")
        }
        let profilesItem = NSMenuItem(title: "Profiles (\(snapshot.profiles.count))", action: nil, keyEquivalent: "")
        let profilesMenu = NSMenu()
        if snapshot.profiles.isEmpty {
            let empty = NSMenuItem(title: "No profiles found", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            profilesMenu.addItem(empty)
        } else {
            for profile in snapshot.profiles {
                let item = NSMenuItem(title: profile, action: #selector(openProfileFolder(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = profile
                profilesMenu.addItem(item)
            }
        }
        profilesItem.submenu = profilesMenu
        menu.addItem(profilesItem)
        if let checkedAt = snapshot.checkedAt {
            addStatusItem("Checked: \(Self.timeFormatter.string(from: checkedAt))")
        }
        if let message = lastActionMessage, !message.isEmpty {
            addStatusItem(message, color: .secondaryLabelColor)
        }

        menu.addItem(.separator())
        addAction("Open Webapp", action: #selector(openWebapp), key: "o")
        addAction("Open Hermes Folder", action: #selector(openHermesFolder))
        addAction("Open Gateway Log", action: #selector(openGatewayLog))
        addAction("Copy Status", action: #selector(copyStatus))
        addAction("Refresh Now", action: #selector(refreshNow), key: "r")
        let restart = NSMenuItem(title: isRestarting ? "Restarting Gateway…" : "Restart Gateway", action: #selector(restartGateway), keyEquivalent: "")
        restart.target = self
        restart.isEnabled = !isRestarting
        menu.addItem(restart)

        menu.addItem(.separator())
        let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = isLaunchAtLoginEnabled() ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(.separator())
        addAction("Quit Hermes Menu Bar", action: #selector(quitApp), key: "q")
    }

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    private func isLaunchAtLoginEnabled() -> Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }

    @objc private func openWebapp() {
        lastActionMessage = "Opening Webapp…"
        rebuildMenu()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let url = HermesProbe.webappLaunchURL()
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let url = url {
                    NSWorkspace.shared.open(url)
                    self.lastActionMessage = "Opened signed-in Webapp tab"
                } else {
                    NSWorkspace.shared.open(HermesProbe.webappBase)
                    self.lastActionMessage = "Opened Webapp (sign-in may be required)"
                }
                let deadline = DispatchTime.now() + 2.0
                DispatchQueue.main.asyncAfter(deadline: deadline) {
                    self.refresh { self.lastActionMessage = nil }
                }
            }
        }
    }

    @objc private func openHermesFolder() {
        NSWorkspace.shared.open(HermesProbe.home)
    }

    @objc private func openProfileFolder(_ sender: NSMenuItem) {
        guard let profile = sender.representedObject as? String else { return }
        let target = profile == "default" ? HermesProbe.home : HermesProbe.home.appendingPathComponent("profiles/\(profile)")
        if FileManager.default.fileExists(atPath: target.path) {
            NSWorkspace.shared.open(target)
        }
    }

    @objc private func copyStatus() {
        let snap = snapshot
        let gateway = snap.gateway.ok ? "running\(snap.gateway.version.map { " v" + $0 } ?? "")" : "down"
        let webapp = snap.webapp.ok ? "running\(snap.webapp.version.map { " v" + $0 } ?? "")" : "down"
        let launchd = snap.launchdRunning.map { $0 ? "running" : "not running" } ?? "unknown"
        let text = "Hermes: \(snap.overall.label)\nGateway API: \(gateway)\nWebapp: \(webapp)\nlaunchd (\(HermesProbe.launchdLabel)): \(launchd)\nProfiles: \(snap.profiles.joined(separator: ", "))"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        lastActionMessage = "Status copied to clipboard"
        rebuildMenu()
    }

    @objc private func openGatewayLog() {
        let log = HermesProbe.home.appendingPathComponent("logs/gateway.log")
        if FileManager.default.fileExists(atPath: log.path) {
            NSWorkspace.shared.open(log)
        } else {
            let logs = log.deletingLastPathComponent()
            if FileManager.default.fileExists(atPath: logs.path) {
                NSWorkspace.shared.open(logs)
            } else {
                NSWorkspace.shared.open(HermesProbe.home)
            }
        }
    }

    @objc private func refreshNow() {
        lastActionMessage = "Refreshing…"
        refresh { [weak self] in
            self?.lastActionMessage = nil
        }
    }

    @objc private func restartGateway() {
        guard !isRestarting else { return }
        isRestarting = true
        lastActionMessage = "Restarting gateway…"
        HermesProbe.restartGateway { [weak self] success, output in
            guard let self = self else { return }
            self.isRestarting = false
            if success {
                self.lastActionMessage = "Gateway restart requested"
                let deadline = DispatchTime.now() + 2.0
                DispatchQueue.main.asyncAfter(deadline: deadline) {
                    self.refresh { self.lastActionMessage = nil }
                }
            } else {
                self.lastActionMessage = "Restart failed"
                self.showAlert(title: "Could not restart Hermes gateway", message: output.isEmpty ? "The restart command failed." : output)
            }
        }
    }

    @objc private func toggleLaunchAtLogin() {
        if #available(macOS 13.0, *) {
            let currentlyOn = SMAppService.mainApp.status == .enabled
            do {
                if currentlyOn {
                    try SMAppService.mainApp.unregister()
                } else {
                    try SMAppService.mainApp.register()
                }
            } catch {
                showAlert(title: "Launch at Login failed", message: error.localizedDescription)
            }
        } else {
            showAlert(title: "Launch at Login unavailable", message: "Requires macOS 13 or newer.")
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func showAlert(title: String, message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }
}

// MARK: - Entry point

let arguments = CommandLine.arguments
if arguments.contains("--check") || arguments.contains("--json") {
    exit(HermesProbe.printCheck(asJSON: arguments.contains("--json")))
}
if let previewIndex = arguments.firstIndex(of: "--render-preview"), previewIndex + 1 < arguments.count {
    exit(StatusIcon.renderPreview(to: arguments[previewIndex + 1]) ? 0 : 1)
}
if arguments.contains("--version") {
    print("hermes-menubar 0.1.4")
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
