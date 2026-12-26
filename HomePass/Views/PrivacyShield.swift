import LocalAuthentication
import SwiftUI

enum OwnerCheck {
    static func verify() async -> Bool {
        let context = LAContext()
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication,
                localizedReason: "HomePass’teki kurulum bilgilerine erişmek için kimliğini doğrula.")
        } catch { return false }
    }
}

struct LockSetting: View {
    @AppStorage("lockEnabled") private var enabled = false
    @State private var failed = false
    @State private var checking = false

    var body: some View {
        Section {
            Toggle(isOn: Binding(get: { enabled }, set: { value in
                checking = true
                Task {
                    if await OwnerCheck.verify() { enabled = value }
                    else { failed = true }
                    checking = false
                }
            })) {
                Label("Uygulama kilidi", systemImage: "lock")
            }.disabled(checking)
        } header: {
            Text("Gizlilik")
        } footer: {
            Text("Uygulamaya döndüğünde Face ID, Touch ID veya cihaz parolası istenir. Kopyalanan kodlar yalnızca bu cihazda 60 saniye kalır.")
        }
        .alert("Kimliğin doğrulanamadı", isPresented: $failed) { Button("Tamam") {} }
    }
}

// A separate scene-local window covers sheets, QR previews and the app switcher snapshot.
struct PrivacyShield: UIViewRepresentable {
    @Environment(\.scenePhase) var phase
    @AppStorage("lockEnabled") private var enabled = false

    @AppStorage("hideRecording") private var protect = true
    func makeUIView(context: Context) -> Host { Host() }
    func updateUIView(_ view: Host, context: Context) { view.update(phase, enabled, protect) }
    static func dismantleUIView(_ view: Host, coordinator: ()) { view.removeShield() }

    final class Host: UIView {
        private var shield: UIWindow?
        private var locked = false
        private var phase = ScenePhase.inactive
        private var initialized = false
        private var generation = 0
        private var interactive = false

        private var wasCaptured = false
        private var protect = true
        @objc private func captureChanged() { render() }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            NotificationCenter.default.removeObserver(self, name: UIScreen.capturedDidChangeNotification, object: nil)
            if window != nil {
                NotificationCenter.default.addObserver(self, selector: #selector(captureChanged), name: UIScreen.capturedDidChangeNotification, object: nil)
                render()
            }
        }

        func update(_ phase: ScenePhase, _ enabled: Bool, _ protect: Bool) {
            self.protect = protect
            let enteredBackground = self.phase != .background && phase == .background
            self.phase = phase
            if !enabled { locked = false }
            if !initialized || enteredBackground {
                locked = enabled
                generation += 1
                removeShield()
            }
            initialized = true
            render()
        }

        func removeShield() {
            let wasKey = shield?.isKeyWindow == true
            shield?.isHidden = true
            shield = nil
            if wasKey { window?.makeKey() }
        }

        private func render() {
            guard let scene = window?.windowScene else { return }
            let captured = protect && scene.screen.isCaptured
            // Before the first activation the opening already covers everything.
            let away = phase != .active && LaunchClock.shared.start != nil
            guard locked || captured || away else { removeShield(); return }
            let needsInteraction = locked || captured
            if shield != nil && interactive == needsInteraction && captured == wasCaptured { return }
            removeShield()
            let cover = UIWindow(windowScene: scene)
            cover.windowLevel = .alert + 1
            let token = generation
            wasCaptured = captured
            if captured {
                cover.rootViewController = UIHostingController(rootView: ContentUnavailableView("Ekran paylaşımı açık", systemImage: "eye.slash", description: Text("Devam etmek için ekran kaydını veya yansıtmayı durdur.")))
            } else {
            cover.rootViewController = UIHostingController(rootView: LockScreen(locked: locked) { [weak self] in
                guard let self, self.generation == token, self.phase != .background else { return }
                self.locked = false
                self.render()
            })
            }
            interactive = needsInteraction
            shield = cover
            if needsInteraction { cover.makeKeyAndVisible() }
            else { cover.isHidden = false }
        }
    }
}

private struct LockScreen: View {
    let locked: Bool
    let unlock: () -> Void
    @State private var checking = false
    @State private var failed = false

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.fill").font(.largeTitle).foregroundStyle(Color.accentColor)
            Text("HomePass").font(.title.bold())
            if locked {
                Button("Kilidi aç") {
                    checking = true
                    Task {
                        if await OwnerCheck.verify() { unlock() }
                        else { failed = true }
                        checking = false
                    }
                }.buttonStyle(.borderedProminent).disabled(checking)
                if failed { Text("Kimliğin doğrulanamadı. Tekrar dene.").font(.footnote) }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemBackground).ignoresSafeArea())
            .overlay { LaunchCover() }
    }
}
