import SwiftUI
import AppKit

@main
struct MenuTimerApp: App {
    @StateObject private var timer = CountdownTimer()

    var body: some Scene {
        MenuBarExtra {
            TimerPanel(timer: timer)
        } label: {
            Text(timer.menuBarLabel)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .frame(width: 52, alignment: .trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class CountdownTimer: ObservableObject {
    @Published var remainingSeconds = 0
    @Published var isRunning = false
    @Published var minutesInput = "5"
    @Published var finished = false
    private var ticker: Timer?
    private var endDate: Date?

    var menuBarLabel: String {
        guard isRunning || remainingSeconds > 0 else { return "⏱ Timer" }
        return format(remainingSeconds)
    }

    func start() {
        guard let minutes = Int(minutesInput), minutes > 0 else { return }
        remainingSeconds = minutes * 60
        finished = false
        isRunning = true
        endDate = Date().addingTimeInterval(TimeInterval(remainingSeconds))
        ticker?.invalidate()
        startTicker()
    }

    func pauseOrResume() {
        guard remainingSeconds > 0 else { return }
        if isRunning {
            tick()
            isRunning = false
            endDate = nil
            ticker?.invalidate()
        } else {
            isRunning = true
            endDate = Date().addingTimeInterval(TimeInterval(remainingSeconds))
            startTicker()
        }
    }

    func reset() {
        ticker?.invalidate()
        ticker = nil
        endDate = nil
        remainingSeconds = 0
        isRunning = false
        finished = false
    }

    private func tick() {
        guard isRunning, let endDate else { return }
        remainingSeconds = max(0, Int(ceil(endDate.timeIntervalSinceNow)))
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
        // The deadline is authoritative; polling only refreshes the displayed second.
        ticker = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    func format(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

import UserNotifications

struct TimerPanel: View {
    @ObservedObject var timer: CountdownTimer

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Minuteur").font(.headline)
            if timer.remainingSeconds > 0 {
                Text(timer.format(timer.remainingSeconds))
                    .font(.system(size: 34, weight: .medium, design: .rounded))
                    .monospacedDigit()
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
