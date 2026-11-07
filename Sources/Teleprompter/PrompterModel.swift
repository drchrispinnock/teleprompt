import AppKit
import Combine
import QuartzCore

/// Single source of truth for the script and scrolling state. Persists user settings to UserDefaults.
@MainActor
final class PrompterModel: ObservableObject {
    private enum Keys {
        static let text = "scriptText"
        static let speed = "scrollSpeed"
        static let fontSize = "fontSize"
        static let opacity = "backgroundOpacity"
    }

    static let speedRange: ClosedRange<Double> = 5...400       // points per second
    static let fontSizeRange: ClosedRange<Double> = 12...96

    private let defaults = UserDefaults.standard

    @Published var text: String {
        didSet { defaults.set(text, forKey: Keys.text); clampOffset() }
    }
    @Published var speed: Double {
        didSet { defaults.set(speed, forKey: Keys.speed) }
    }
    @Published var fontSize: Double {
        didSet { defaults.set(fontSize, forKey: Keys.fontSize) }
    }
    @Published var backgroundOpacity: Double {
        didSet { defaults.set(backgroundOpacity, forKey: Keys.opacity) }
    }
    @Published private(set) var isPlaying = false
    /// How far the script has scrolled up, in points.
    @Published var offset: CGFloat = 0

    /// Measured by the view; used to know when the end of the script is reached.
    var contentHeight: CGFloat = 0 { didSet { clampOffset() } }
    var viewportHeight: CGFloat = 0

    private var timer: Timer?
    private var lastTick: CFTimeInterval = 0

    init() {
        text = defaults.string(forKey: Keys.text) ?? PrompterModel.sampleScript
        speed = (defaults.object(forKey: Keys.speed) as? Double) ?? 40
        fontSize = (defaults.object(forKey: Keys.fontSize) as? Double) ?? 28
        backgroundOpacity = (defaults.object(forKey: Keys.opacity) as? Double) ?? 0.8
    }

    /// Scrolling stops once the last line reaches the top third of the window.
    var maxOffset: CGFloat { max(0, contentHeight - viewportHeight / 3) }
    var atEnd: Bool { offset >= maxOffset - 0.5 }

    // MARK: Transport

    func togglePlay() { isPlaying ? pause() : play() }

    func play() {
        guard !isPlaying else { return }
        if atEnd { offset = 0 }
        isPlaying = true
        lastTick = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func pause() {
        isPlaying = false
        timer?.invalidate()
        timer = nil
    }

    func restart() {
        offset = 0
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = now - lastTick
        lastTick = now
        offset += CGFloat(speed * dt)
        if offset >= maxOffset {
            offset = maxOffset
            pause()
        }
    }

    // MARK: Adjustments

    func faster() { speed = min(Self.speedRange.upperBound, speed * 1.15) }
    func slower() { speed = max(Self.speedRange.lowerBound, speed / 1.15) }
    func biggerText() { fontSize = min(Self.fontSizeRange.upperBound, fontSize + 2) }
    func smallerText() { fontSize = max(Self.fontSizeRange.lowerBound, fontSize - 2) }

    /// Manual scroll (trackpad / arrow keys). Positive moves forward through the script.
    func nudge(by delta: CGFloat) {
        offset += delta
        clampOffset()
    }

    private func clampOffset() {
        offset = min(max(0, offset), maxOffset)
    }

    static let sampleScript = """
    Welcome to Teleprompter.

    This window sits just under your camera, so you can read while still looking at the lens.

    Press ⌃⌥Space to start and stop scrolling — it works even while your video call app is in front.

    ⌃⌥↑ and ⌃⌥↓ change the speed. ⌃⌥R jumps back to the top. ⌃⌥H hides or shows this window.

    Hover over the window for on-screen controls, or click the menu bar icon to edit your script.
    """
}
