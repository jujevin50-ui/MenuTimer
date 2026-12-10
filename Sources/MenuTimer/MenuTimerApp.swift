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
    private var blinkTimer: Timer?
    private var blinkIsVisible = true

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: 58)
        statusItem.length = 58
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePopover(_:))
        statusItem.button?.sendAction(on: .leftMouseUp)

        popover = NSPopover()
        popover.behavior = .transient
        popover.contentSize = NSSize(width: 320, height: 390)
        popover.contentViewController = NSHostingController(rootView: TimerPanel(timer: countdown))

        countdown.onDisplayChange = { [weak self] label, shouldBlink in
            self?.setStatusLabel(label, shouldBlink: shouldBlink)
        }
        countdown.onCompactLayoutChange = { [weak self] isCompact in
            self?.popover.contentSize = NSSize(width: 320, height: isCompact ? 280 : 390)
        }
        setStatusLabel(countdown.menuBarLabel, shouldBlink: false)
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        countdown.acknowledgeCompletion()
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    private func setStatusLabel(_ label: String, shouldBlink: Bool) {
        blinkTimer?.invalidate()
        blinkTimer = nil
        blinkIsVisible = true
        statusItem.button?.wantsLayer = true
        statusItem.button?.layer?.cornerRadius = 12
        renderStatusLabel(label)
        setStatusBackground(shouldBlink ? .systemRed : .clear)

        guard shouldBlink else { return }
        blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.55, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.blinkIsVisible.toggle()
            self.setStatusBackground(self.blinkIsVisible ? .systemRed : .clear)
        }
    }

    private func renderStatusLabel(_ label: String) {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        statusItem.button?.attributedTitle = NSAttributedString(
            string: label,
            attributes: [.font: font, .foregroundColor: NSColor.labelColor]
        )
    }

    private func setStatusBackground(_ color: NSColor) {
        statusItem.button?.layer?.backgroundColor = color.cgColor
    }
}

@MainActor
final class CountdownTimer: ObservableObject {
    @Published var remainingSeconds = 0
    @Published var isRunning = false
    @Published var minutesInput = "5"
    @Published var finished = false
    @Published private(set) var totalDurationSeconds = 0
    @Published private(set) var completionAcknowledged = false
    var onDisplayChange: ((String, Bool) -> Void)?
    var onCompactLayoutChange: ((Bool) -> Void)?

    private var ticker: Timer?
    private var endDate: Date?

    var menuBarLabel: String {
        if finished { return "00:00" }
        guard isRunning || remainingSeconds > 0 else { return "Timer" }
        return format(remainingSeconds)
    }

    var progress: Double {
        guard totalDurationSeconds > 0 else { return 0 }
        return Double(remainingSeconds) / Double(totalDurationSeconds)
    }

    func start() {
        guard let minutes = Int(minutesInput) else { return }
        start(minutes: minutes)
    }

    func start(minutes: Int) {
        guard minutes > 0 else { return }
        minutesInput = String(minutes)
        remainingSeconds = minutes * 60
        totalDurationSeconds = remainingSeconds
        finished = false
        completionAcknowledged = false
        isRunning = true
        endDate = Date().addingTimeInterval(TimeInterval(remainingSeconds))
        startTicker()
        notifyLabelChanged()
        onCompactLayoutChange?(true)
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
        totalDurationSeconds = 0
        isRunning = false
        finished = false
        completionAcknowledged = false
        notifyLabelChanged()
        onCompactLayoutChange?(false)
    }

    func acknowledgeCompletion() {
        guard finished, !completionAcknowledged else { return }
        completionAcknowledged = true
        notifyLabelChanged()
    }

    private func tick() {
        guard isRunning, let endDate else { return }
        let updatedSeconds = max(0, Int(ceil(endDate.timeIntervalSinceNow)))
        guard updatedSeconds != remainingSeconds else { return }
        remainingSeconds = updatedSeconds

        if remainingSeconds == 0 {
            ticker?.invalidate()
            ticker = nil
            self.endDate = nil
            isRunning = false
            finished = true
            completionAcknowledged = false
            onCompactLayoutChange?(false)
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
        notifyLabelChanged()
    }

    private func startTicker() {
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func notifyLabelChanged() {
        onDisplayChange?(menuBarLabel, finished && !completionAcknowledged)
    }

    func format(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

struct TimerPanel: View {
    @ObservedObject var timer: CountdownTimer

    private let presets = [
        TimerPreset(minutes: 5, symbol: "cup.and.saucer"),
        TimerPreset(minutes: 10, symbol: "bolt"),
        TimerPreset(minutes: 15, symbol: "hourglass"),
        TimerPreset(minutes: 25, symbol: "scope"),
        TimerPreset(minutes: 30, symbol: "clock"),
        TimerPreset(minutes: 60, symbol: "timer")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                if timer.finished {
                    Label("Temps écoulé", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.green)
                        .transition(.opacity)
                }
                Spacer()
                Button {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Image(systemName: "power")
                        .font(.system(size: 13, weight: .medium))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Quitter")
                .accessibilityLabel("Quitter le minuteur")
            }

            if timer.remainingSeconds > 0 {
                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .stroke(Color.primary.opacity(0.08), lineWidth: 7)
                        Circle()
                            .trim(from: 0, to: timer.progress)
                            .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Text(timer.format(timer.remainingSeconds))
                            .font(.system(size: 34, weight: .medium, design: .monospaced))
                            .contentTransition(.opacity)
                    }
                    .frame(width: 148, height: 148)
                    .animation(.easeInOut(duration: 0.35), value: timer.progress)

                    HStack(spacing: 10) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { timer.pauseOrResume() }
                        } label: {
                            Label(timer.isRunning ? "Pause" : "Reprendre", systemImage: timer.isRunning ? "pause.fill" : "play.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)

                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { timer.reset() }
                        } label: {
                            Label("Réinitialiser", systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    }
                }
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(presets) { preset in
                            Button {
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    timer.start(minutes: preset.minutes)
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: preset.symbol)
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(Color.accentColor)
                                        .frame(width: 22)
                                    Text("\(preset.minutes) minutes")
                                        .font(.body.weight(.medium))
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.horizontal, 12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .frame(height: 42)
                                .contentShape(RoundedRectangle(cornerRadius: 9))
                            }
                            .buttonStyle(QuickDurationButtonStyle())
                            .accessibilityLabel("Démarrer un minuteur de \(preset.minutes) minutes")
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .frame(height: 282)

                Divider()
                HStack(spacing: 8) {
                    Text("Autre")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("Minutes", text: $timer.minutesInput)
                        .frame(width: 58)
                        .textFieldStyle(.roundedBorder)
                    Button("Démarrer") { timer.start() }
                        .buttonStyle(.bordered)
                        .keyboardShortcut(.defaultAction)
                }
                .onSubmit { timer.start() }
            }

        }
        .animation(.easeInOut(duration: 0.2), value: timer.finished)
        .padding(14)
        .frame(width: 320, height: timer.remainingSeconds > 0 ? 280 : 390)
    }
}

private struct TimerPreset: Identifiable {
    let minutes: Int
    let symbol: String
    var id: Int { minutes }
}

private struct QuickDurationButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: 9)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.13 : 0.055))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 9)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
