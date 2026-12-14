import Foundation

enum FanProtocol {
    static func acknowledges(_ data: Data, command: Data) -> Bool {
        let bytes = Array(data), sent = Array(command)
        return bytes.count >= 4 && sent.count >= 2 && bytes[0] == 0xfe && bytes[1] == sent[0] && bytes[3] == sent[1]
    }
    static func commands(speed: Int) -> [Data] {
        let value = UInt8(max(0, min(100, speed)))
        return value == 0 ? [Data([4, 1, 0, 0])] : [Data([4, 4, 0, 0]), Data([2, value, 0, 0])]
    }
    static func telemetry(_ data: Data) -> FanTelemetry? {
        let bytes = Array(data)
        guard bytes.count >= 4 else { return nil }
        if bytes[0] == 0xfd {
            let mode = bytes[3]
            guard (1...5).contains(mode) else { return nil }
            if mode == 1 || mode == 5 { return FanTelemetry(mode: mode, speed: 0) }
            if mode == 4 {
                guard bytes[2] <= 100 else { return nil }
                return FanTelemetry(mode: mode, speed: Int(bytes[2]))
            }
            return FanTelemetry(mode: mode, speed: nil)
        }
        if bytes[0] == 0xfe, bytes[1] == 2, bytes[3] <= 100 {
            return FanTelemetry(mode: nil, speed: Int(bytes[3]))
        }
        if bytes[0] == 0xfe, bytes[1] == 4, (1...5).contains(bytes[3]) {
            return FanTelemetry(mode: bytes[3], speed: bytes[3] == 1 || bytes[3] == 5 ? 0 : nil)
        }
        return nil
    }
}

struct FanTelemetry: Equatable {
    let mode: UInt8?
    let speed: Int?
}

struct CommandBuffer {
    private var packets: [Data] = []
    mutating func replace(speed: Int) { packets = FanProtocol.commands(speed: speed) }
    mutating func next() -> Data? { packets.isEmpty ? nil : packets.removeFirst() }
    mutating func clear() { packets.removeAll() }
}
