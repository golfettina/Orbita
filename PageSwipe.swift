import Foundation

// Only direct, horizontal trackpad gestures qualify. Momentum never navigates.
struct PageSwipe {
    enum Axis { case undecided, horizontal, vertical }
    enum Signal: Equatable { case preview(Double), finish(Int), cancel }
    private(set) var axis = Axis.undecided
    private var x = 0.0, y = 0.0
    var started = false
    mutating func begin() { self = PageSwipe(); started = true }
    mutating func move(x dx: Double, y dy: Double) -> Signal? {
        guard started else { return nil }
        x += dx; y += dy
        if axis == .undecided {
            if abs(x) > 9 && abs(x) > 1.4 * abs(y) { axis = .horizontal }
            else if abs(y) > 9 && abs(y) >= abs(x) / 1.4 { axis = .vertical }
        }
        guard axis == .horizontal else { return nil }
        return .preview(max(-1.3, min(1.3, x / 82)))
    }
    mutating func end(cancelled: Bool) -> Signal? {
        defer { self = PageSwipe() }
        guard started, axis == .horizontal else { return nil }
        guard !cancelled, abs(x) >= 82 else { return .cancel }
        return .finish(x > 0 ? -1 : 1)
    }
}

