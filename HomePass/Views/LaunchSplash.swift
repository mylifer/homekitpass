import SwiftUI

// One clock per process: the opening plays on a cold start and never when returning to the app.
@MainActor @Observable
final class LaunchClock {
    static let shared = LaunchClock()
    nonisolated static let reveal = 1.12
    nonisolated static let end = 1.4

    // Nil until the first scene becomes active; the cover stays opaque until then.
    private(set) var start: Date?
    private(set) var revealing = false
    private(set) var finished = false

    private init() {
        guard UserDefaults.standard.bool(forKey: "skipLaunchSplash") else { return }
        start = .now
        revealing = true
        finished = true
    }

    func begin() {
        guard start == nil else { return }
        let lead = 0.1
        start = Date.now.addingTimeInterval(lead)
        Task {
            try? await Task.sleep(for: .seconds(lead + Self.reveal))
            withAnimation(.easeOut(duration: 0.58)) { revealing = true }
            try? await Task.sleep(for: .seconds(Self.end - Self.reveal + 0.05))
            finished = true
        }
    }
}

struct LaunchSplash: ViewModifier {
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            // Anchored at the top so that no window edge shows while the app settles.
            .scaleEffect(LaunchClock.shared.revealing || reduceMotion ? 1 : 1.05, anchor: .top)
            .overlay { LaunchCover() }
            .onChange(of: phase, initial: true) {
                if phase == .active { LaunchClock.shared.begin() }
            }
    }
}

// Also laid over the lock screen, which lives in its own window.
struct LaunchCover: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let clock = LaunchClock.shared
        if !clock.finished {
            TimelineView(.animation(minimumInterval: nil, paused: clock.start == nil)) { timeline in
                let time = clock.start.map { max(0, timeline.date.timeIntervalSince($0)) } ?? 0
                Canvas { context, size in
                    LaunchDrawing(time: time, dark: scheme == .dark, still: reduceMotion).draw(in: context, size: size)
                }
            }
            .contentShape(Rectangle())
            .allowsHitTesting(!clock.revealing)
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
    }
}

// A dot appears, the ring opens out of it, the roof runs down both sides and the dot moves to the edge.
// Lengths are in the app icon's 1024-point grid, measured from its centre.
private struct LaunchDrawing {
    let time: Double
    let dark: Bool
    let still: Bool

    private let ring = 300.0
    private let line = 64.0
    private let dot = 82.0
    private let gap = 36.0
    private let rest = CGPoint(x: 254, y: 159)

    func draw(in context: GraphicsContext, size: CGSize) {
        let fade = smooth(LaunchClock.reveal, LaunchClock.end)
        background(context, size, opacity: 1 - fade)

        let logoOpacity = (1 - progress(0, 0.6, of: fade)) * (still ? progress(0, 0.2, of: time) : 1)
        guard logoOpacity > 0 else { return }
        let growth: Double = still ? 1 : 1 + 0.06 * smooth(1.05, 1.4)
        let side = Double(min(size.width, size.height))
        let scale: Double = 0.27 * min(1.25, side / 393) * growth
        var logo = context
        logo.opacity = logoOpacity
        logo.translateBy(x: size.width / 2, y: size.height / 2)
        logo.scaleBy(x: scale, y: scale)
        // Drawn as one layer so that the gap around the dot is a real cut-out.
        logo.drawLayer { mark($0) }
    }

    private func background(_ context: GraphicsContext, _ size: CGSize, opacity: Double) {
        guard opacity > 0 else { return }
        let area = Path(CGRect(origin: .zero, size: size))
        let top = dark ? color(0x123C43) : color(0xFFFFFF)
        let bottom = dark ? color(0x061A1E) : color(0xEDF1F4)
        var backdrop = context
        backdrop.opacity = opacity
        backdrop.drawLayer { layer in
            // Starts as the system launch screen's flat colour, so the hand-over is invisible.
            layer.fill(area, with: .color(Color("LaunchBackground")))
            layer.opacity = progress(0, 0.3, of: time)
            layer.fill(area, with: .linearGradient(Gradient(colors: [top, bottom]), startPoint: .zero,
                                                   endPoint: CGPoint(x: 0, y: size.height)))
        }
    }

    private func mark(_ layer: GraphicsContext) {
        let ink = GraphicsContext.Shading.color(dark ? .white : color(0x0B4A50))
        let appear = spring(0, 2.6, 0.6), open = spring(0.34, 1.75, 0.68), move = spring(0.4, 1.75, 0.7)
        let roof = still ? 1 : smooth(0.46, 0.88)

        if open > 0 {
            layer.stroke(circle(.zero, 60 + (ring - 60) * open), with: ink, lineWidth: line * min(1, open * 1.15))
        }
        if roof > 0.07 {
            layer.stroke(roofPath.trimmedPath(from: 0.5 - roof / 2, to: 0.5 + roof / 2), with: ink,
                         style: StrokeStyle(lineWidth: line * min(1, 0.4 + roof), lineCap: .round, lineJoin: .round))
        }
        let centre = CGPoint(x: rest.x * move, y: rest.y * move)
        let radius = max(0, dot * (1.25 - 0.25 * min(1, max(0, move))) * appear)
        var cut = layer
        cut.blendMode = .destinationOut
        cut.fill(circle(centre, radius + gap * min(1, max(0, open * 4))), with: .color(.black))
        layer.fill(circle(centre, radius), with: .color(dark ? color(0x2FE0D0) : color(0x00B8AE)))
    }

    private var roofPath: Path {
        Path { path in
            path.move(to: CGPoint(x: -254, y: 159))
            path.addLine(to: CGPoint(x: -43, y: -57.8))
            path.addQuadCurve(to: CGPoint(x: 43, y: -57.8), control: CGPoint(x: 0, y: -102))
            path.addLine(to: CGPoint(x: 254, y: 159))
        }
    }

    private func circle(_ centre: CGPoint, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
    }

    private func color(_ hex: Int) -> Color {
        Color(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }

    private func progress(_ from: Double, _ to: Double, of value: Double) -> Double {
        min(1, max(0, (value - from) / (to - from)))
    }

    private func smooth(_ from: Double, _ to: Double) -> Double {
        let t = progress(from, to, of: time)
        return t * t * t * (t * (6 * t - 15) + 10)
    }

    // Damped spring from 0 to 1. With Reduce Motion everything is already in place.
    private func spring(_ delay: Double, _ frequency: Double, _ damping: Double) -> Double {
        if still { return 1 }
        let t = time - delay
        guard t > 0 else { return 0 }
        let speed = 2 * Double.pi * frequency, wave = speed * (1 - damping * damping).squareRoot()
        return 1 - exp(-damping * speed * t) * (cos(wave * t) + damping * speed / wave * sin(wave * t))
    }
}
