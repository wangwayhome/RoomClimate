import SwiftUI
import Network
import Charts

@main
struct RoomClimateApp: App {
    var body: some Scene {
        WindowGroup { Dashboard() }
    }
}

struct Dashboard: View {
    @StateObject private var monitor = Monitor()
    @Environment(\.scenePhase) private var phase
    private let ocean = Color(red: 0.09, green: 0.47, blue: 0.69)
    private let pine = Color(red: 0.03, green: 0.53, blue: 0.44)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Picker("Source", selection: Binding(
                        get: { monitor.demo }, set: { monitor.switchMode($0) }
                    )) {
                        Text("Demo").tag(true)
                        Text("Nearby").tag(false)
                    }
                    .pickerStyle(.segmented)

                    if monitor.demo {
                        HStack {
                            Label("Simulated data", systemImage: "waveform.path.ecg")
                            Spacer()
                            Button(monitor.paused ? "Resume" : "Pause") { monitor.togglePause() }
                                .buttonStyle(.bordered)
                        }
                    } else {
                        sensorPicker
                    }

                    if let issue = monitor.issue {
                        Label(issue, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                    if let last = monitor.history.points.last {
                        HStack {
                            Label(statusText, systemImage: monitor.stale ? "clock.badge.exclamationmark" : "clock")
                            Spacer()
                            Text(Date(timeIntervalSinceReferenceDate: last.id), style: .time)
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(monitor.stale ? Color.orange : Color.secondary)
                        metric("Temperature", icon: "thermometer.medium", unit: "°C",
                               key: \.celsius, color: pine)
                        metric("Relative humidity", icon: "drop.fill", unit: "%",
                               key: \.humidity, color: ocean)
                        Text("Last \(monitor.history.points.count) samples · Times are local")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Room Climate")
        }
        .onAppear { monitor.start() }
        .onDisappear { monitor.stop() }
        .onChange(of: phase) { _, value in
            if value == .active { monitor.start() } else { monitor.stop() }
        }
    }

    private var statusText: String {
        if monitor.stale { return "Stale · Last reading" }
        if monitor.paused { return "Paused" }
        return monitor.demo ? "Demo sample" : "Last received"
    }

    private var sensorPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Local sensors").font(.headline)
                Spacer()
                Button("Rescan") { monitor.switchMode(false) }
            }
            if monitor.devices.isEmpty {
                Label("Looking for sensors on this Wi-Fi network…", systemImage: "wifi")
                Text("Check Local Network access and make sure both devices are on the same Wi-Fi.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(monitor.devices, id: \.self) { device in
                Button {
                    monitor.select(device)
                } label: {
                    Label(device.displayName, systemImage: device == monitor.selected
                          ? "checkmark.circle.fill" : "sensor.fill")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
            }
            if let selected = monitor.selected, !monitor.devices.contains(selected) {
                Text("Reconnecting to \(selected.displayName)…").font(.footnote)
            } else if monitor.selected != nil && monitor.history.points.isEmpty {
                Text("Waiting for the first reading…").font(.footnote)
            }
        }
    }

    private func metric(_ title: String, icon: String, unit: String,
                        key: KeyPath<Reading, Double>, color: Color) -> some View {
        let points = monitor.history.points
        let ink = monitor.stale ? Color.secondary : color
        return VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon).font(.headline).foregroundStyle(ink)
            if let last = points.last {
                let value = last.reading[keyPath: key].formatted(.number.precision(.fractionLength(1)))
                Text("\(value) \(unit)")
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .monospacedDigit()
            }
            Chart(points) { point in
                let date = Date(timeIntervalSinceReferenceDate: point.id)
                let value = point.reading[keyPath: key]
                LineMark(x: .value("Time", date), y: .value(title, value))
                    .foregroundStyle(ink).lineStyle(StrokeStyle(lineWidth: 2.5))
                if point.id == points.last?.id {
                    PointMark(x: .value("Time", date), y: .value(title, value))
                        .foregroundStyle(ink)
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .chartXAxis(.hidden)
            .frame(height: 82)
            .accessibilityLabel("\(title) trend")
        }
        .padding(20)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
    }
}
