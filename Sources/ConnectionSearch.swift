/// A search session is started by the user, never by launching the app.
struct ConnectionSearch {
    static let maximumAttempts = 3
    private(set) var isActive = false
    private(set) var attempts = 0
    var canAttempt: Bool { isActive && attempts < Self.maximumAttempts }
    mutating func startSession() {
        isActive = true
        attempts = 0
    }
    mutating func beginAttempt() -> Bool {
        guard canAttempt else { return false }
        attempts += 1
        return true
    }
    mutating func connected() {
        if isActive { attempts = 0 }
    }
    mutating func stopSession() {
        isActive = false
        attempts = 0
    }
}
