import Foundation

func check(_ condition: Bool, _ label: String) {
    if !condition { fatalError("Failed: \(label)") }
}

let packet = FileHandle.standardInput.readDataToEndOfFile()
let expected = Reading(v: 1, celsius: 25, humidity: 56.5)
for split in 0..<packet.count {
    var decoder = FrameDecoder()
    check(try decoder.push(packet.prefix(split)) == nil, "partial frame")
    check(try decoder.push(packet.dropFirst(split)) == expected, "firmware interoperability")
}
check(!packet.isEmpty, "missing C++ frame")

for line in [
    "garbage",
    #"{"v":1,"error":"sensor"}"#,
    #"{"v":2,"celsius":25,"humidity":30}"#,
    #"{"v":1,"celsius":25,"humidity":101}"#,
    #"{"v":1,"celsius":-46,"humidity":30}"#,
    #"{"v":1,"humidity":30}"#,
    String(repeating: " ", count: 257)
] {
    var decoder = FrameDecoder()
    do {
        _ = try decoder.push(Data((line + "\n").utf8))
        fatalError("Accepted invalid frame")
    } catch { /* Expected. */ }
}

var history = History()
check(!history.stale(at: 0), "empty history")
for i in 0..<100 { history.record(expected, at: Double(i)) }
check(history.points.count == 60 && history.points.first?.id == 40, "bounded history")
check(!history.stale(at: 108.99) && history.stale(at: 109), "10 second boundary")
history.record(expected, at: 115)
check(history.points.count == 1, "avoid interpolating across outage")
let demo = Monitor()
demo.start()
check(demo.demo && demo.history.points.count == 30, "offline demo")
demo.togglePause()
check(demo.paused, "pause")
if CommandLine.arguments.contains("--timing") {
    RunLoop.main.run(until: Date().addingTimeInterval(11.4))
    check(demo.stale, "paused data should be marked stale")
    demo.togglePause()
    RunLoop.main.run(until: Date().addingTimeInterval(2.4))
    check(!demo.stale && (1...2).contains(demo.history.points.count), "resume with fresh samples")
    print("PASS · timer marked data stale and recovered on resume")
}
demo.switchMode(true)
check(!demo.paused && demo.history.points.count == 30, "restart demo")
demo.stop()
print("PASS · CRC, conversion, \(packet.count) packet splits, validation, freshness, history, demo")
