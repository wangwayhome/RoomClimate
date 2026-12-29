import Foundation

struct Reading: Codable, Equatable {
    let v: Int
    let celsius: Double
    let humidity: Double

    static func demo(tick: Int) -> Self {
        Reading(v: 1, celsius: 23.4 + 0.8 * sin(Double(tick) / 5),
                humidity: 52 + 4 * cos(Double(tick) / 7))
    }
}

enum FrameError: Error {
    case oversized, unsupported, sensor, invalid
}

// TCP may split a single line into multiple packets. Limit data before parsing it.
struct FrameDecoder {
    private var buffer = Data()

    mutating func push(_ bytes: Data) throws -> Reading? {
        for byte in bytes {
            if byte == 10 {
                defer { buffer.removeAll(keepingCapacity: true) }
                let json = JSONDecoder()
                struct Header: Decodable { let v: Int; let error: String? }
                let header = try json.decode(Header.self, from: buffer)
                guard header.v == 1 else { throw FrameError.unsupported }
                guard header.error == nil else { throw FrameError.sensor }
                let value = try json.decode(Reading.self, from: buffer)
                guard (-45...130).contains(value.celsius),
                      (0...100).contains(value.humidity) else { throw FrameError.invalid }
                return value
            }
            guard buffer.count < 256 else { throw FrameError.oversized }
            buffer.append(byte)
        }
        return nil
    }
}

struct ObservationPoint: Identifiable {
    let id: TimeInterval
    let reading: Reading
}

struct History {
    private(set) var points: [ObservationPoint] = []

    mutating func record(_ reading: Reading, at time: TimeInterval) {
        if stale(at: time) { points.removeAll() }
        points.append(ObservationPoint(id: time, reading: reading))
        if points.count > 60 { points.removeFirst(points.count - 60) }
    }

    func stale(at now: TimeInterval) -> Bool {
        guard let last = points.last else { return false }
        return now - last.id >= 10
    }
}
