import Foundation
import Network
import Combine

// Network.framework callbacks and the timer all run on the main queue.
final class Monitor: ObservableObject {
    @Published private(set) var history = History()
    @Published private(set) var devices: [NWEndpoint] = []
    @Published private(set) var selected: NWEndpoint?
    @Published private(set) var demo = true
    @Published private(set) var paused = false
    @Published private(set) var issue: String?
    @Published private(set) var now = Date().timeIntervalSinceReferenceDate

    private var browser: NWBrowser?
    private var connection: NWConnection?
    private var timer: Timer?
    private var frame = FrameDecoder()
    private var tick = 0
    private var started: TimeInterval = 0

    var stale: Bool { history.stale(at: now) }

    func start() {
        guard timer == nil else { return }
        now = Date().timeIntervalSinceReferenceDate
        if demo {
            if history.points.isEmpty && !paused {
                for i in 0..<30 {
                    history.record(.demo(tick: i), at: now - Double(29 - i) * 2)
                }
                tick = 30
            }
        } else {
            browse()
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.update()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        browser?.cancel()
        browser = nil
        devices = []
        disconnect()
    }

    func switchMode(_ useDemo: Bool) {
        stop()
        demo = useDemo
        selected = nil
        history = History()
        paused = false
        issue = nil
        tick = 0
        start()
    }

    func select(_ endpoint: NWEndpoint) {
        disconnect()
        selected = endpoint
        history = History()
        issue = nil
        poll(endpoint)
    }

    func togglePause() { paused.toggle() }

    private func update() {
        now = Date().timeIntervalSinceReferenceDate
        tick += 1
        if demo {
            if !paused && tick.isMultiple(of: 2) {
                history.record(.demo(tick: tick / 2 + 15), at: now)
            }
        } else if connection != nil {
            if now - started >= 4 { disconnect("Connection timed out") }
        } else if let endpoint = selected, tick.isMultiple(of: 2) {
            poll(endpoint)
        }
    }

    private func browse() {
        let search = NWBrowser(for: .bonjour(type: "_roomclimate._tcp", domain: "local."), using: .tcp)
        browser = search
        search.stateUpdateHandler = { [weak self, weak search] state in
            guard let self, let search, self.browser === search else { return }
            switch state {
            case .waiting(_), .failed(_): self.issue = "Check Wi-Fi and Local Network permission."
            case .ready: self.issue = nil
            default: break
            }
        }
        search.browseResultsChangedHandler = { [weak self, weak search] results, _ in
            guard let self, let search, self.browser === search else { return }
            self.devices = results.map(\.endpoint).sorted { $0.displayName < $1.displayName }
        }
        search.start(queue: .main)
    }

    private func poll(_ endpoint: NWEndpoint) {
        let link = NWConnection(to: endpoint, using: .tcp)
        connection = link
        started = Date().timeIntervalSinceReferenceDate
        frame = FrameDecoder()
        link.stateUpdateHandler = { [weak self, weak link] state in
            guard let self, let link, self.connection === link else { return }
            switch state {
            case .ready: self.read(link)
            case .failed(_): self.disconnect("Sensor unreachable")
            default: break
            }
        }
        link.start(queue: .main)
    }

    private func read(_ link: NWConnection) {
        link.receive(minimumIncompleteLength: 1, maximumLength: 257) { [weak self, weak link] data, _, done, error in
            guard let self, let link, self.connection === link else { return }
            do {
                if let data, let reading = try self.frame.push(data) {
                    self.now = Date().timeIntervalSinceReferenceDate
                    self.history.record(reading, at: self.now)
                    self.disconnect()
                } else if done || error != nil {
                    self.disconnect("Incomplete sensor response")
                } else {
                    self.read(link)
                }
            } catch FrameError.sensor {
                self.disconnect("Check SHT40 wiring")
            } catch {
                self.disconnect("Invalid sensor response")
            }
        }
    }

    private func disconnect(_ message: String? = nil) {
        connection?.cancel()
        connection = nil
        issue = message
    }
}

extension NWEndpoint {
    var displayName: String {
        if case let .service(name, _, _, _) = self { return name }
        return "Room sensor"
    }
}
