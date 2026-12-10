import AppKit
import SwiftUI
import UserNotifications

@main
struct MenuTimerApp: App {
    @NSApplicationDelegateAdaptor(MenuTimerDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class MenuTimerDelegate: NSObject, NSApplicationDelegate {
    private let countdown = CountdownTimer()
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: 58)
        statusItem.length = 58
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePopover(_:))
        statusItem.button?.sendAction(on: .leftMouseUp)

        popover = NSPopover()
        popover.behavior = .transient
        popover.contentSize = NSSize(width: 260, height: 190)
        popover.contentViewController = NSHostingController(rootView: TimerPanel(timer: countdown))

        countdown.onDisplayChange = { [weak self] label in
            self?.setStatusLabel(label)
        }
        setStatusLabel(countdown.menuBarLabel)
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    private func setStatusLabel(_ label: String) {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        statusItem.button?.attributedTitle = NSAttributedString(
            string: label,
            attributes: [.font: font]
        )
    }
}

@MainActor
final class CountdownTimer: ObservableObject {
    @Published var remainingSeconds = 0
    @Published var isRunning = false
    @Published var minutesInput = "5"
    @Published var finished = false
    var onDisplayChange: ((String) -> Void)?

    private var ticker: Timer?
    private var endDate: Date?

    var menuBarLabel: String {
        guard isRunning || remainingSeconds > 0 else { return "Timer" }
        return format(remainingSeconds)
    }

    func start() {
        guard let minutes = Int(minutesInput), minutes > 0 else { return }
        remainingSeconds = minutes * 60
        finished = false
        isRunning = true
        endDate = Date().addingTimeInterval(TimeInterval(remainingSeconds))
        startTicker()
        notifyLabelChanged()
    }

    func pauseOrResume() {
        guard remainingSeconds > 0 else { return }
        if isRunning {
            tick()
            isRunning = false
            endDate = nil
            ticker?.invalidate()
            ticker = nil
        } else {
            isRunning = true
            endDate = Date().addingTimeInterval(TimeInterval(remainingSeconds))
            startTicker()
        }
        notifyLabelChanged()
    }

    func reset() {
        ticker?.invalidate()
        ticker = nil
        endDate = nil
        remainingSeconds = 0
        isRunning = false
        finished = false
        notifyLabelChanged()
    }

    private func tick() {
        guard isRunning, let endDate else { return }
        let updatedSeconds = max(0, Int(ceil(endDate.timeIntervalSinceNow)))
        guard updatedSeconds != remainingSeconds else { return }
        remainingSeconds = updatedSeconds
        notifyLabelChanged()

        if remainingSeconds == 0 {
            ticker?.invalidate()
            ticker = nil
            self.endDate = nil
            isRunning = false
            finished = true
            NSSound.beep()
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
                guard granted else { return }
                let content = UNMutableNotificationContent()
                content.title = "Minuteur terminé"
                content.body = "Le compte à rebours est terminé."
                content.sound = .default
                let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
                UNUserNotificationCenter.current().add(request)
            }
        }
    }

    private func startTicker() {
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func notifyLabelChanged() {
        onDisplayChange?(menuBarLabel)
    }

    func format(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

struct TimerPanel: View {
    @ObservedObject var timer: CountdownTimer

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Minuteur").font(.headline)
            if timer.remainingSeconds > 0 {
                Text(timer.format(timer.remainingSeconds))
                    .font(.system(size: 34, weight: .medium, design: .monospaced))
                    .frame(maxWidth: .infinity)
                HStack {
                    Button(timer.isRunning ? "Pause" : "Reprendre") { timer.pauseOrResume() }
                    Button("Réinitialiser") { timer.reset() }
                }
            } else {
                HStack(spacing: 8) {
                    TextField("Minutes", text: $timer.minutesInput)
                        .frame(width: 65)
                        .textFieldStyle(.roundedBorder)
                    Text("minutes")
                    Spacer()
                    Button("Démarrer") { timer.start() }
                        .keyboardShortcut(.defaultAction)
                }
                .onSubmit { timer.start() }
            }
            if timer.finished {
                Label("Temps écoulé", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            Divider()
            Button("Quitter") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .padding(16)
        .frame(width: 260)
    }
}
