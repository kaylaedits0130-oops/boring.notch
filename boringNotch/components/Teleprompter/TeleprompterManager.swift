//
//  TeleprompterManager.swift
//  boringNotch
//
//  Scroll state for the teleprompter tab. Speed is set in words per minute and
//  turned into points per second from the measured height of the script.
//

import AppKit
import Combine
import Defaults
import SwiftUI

@MainActor
final class TeleprompterManager: ObservableObject {
    static let shared = TeleprompterManager()

    @Published private(set) var isPlaying = false
    @Published private(set) var countdown: Int?
    @Published var offset: CGFloat = 0

    /// Height of the rendered script and of one line, reported by TeleprompterView.
    var contentHeight: CGFloat = 1
    var lineHeight: CGFloat = 20

    private var timer: Timer?
    private var lastTick: CFTimeInterval?
    private var countdownTask: Task<Void, Never>?

    private init() {}

    // MARK: Derived values

    /// While true, BoringViewModel.close() leaves the notch open.
    var holdsNotchOpen: Bool {
        (isPlaying || countdown != nil) && Defaults[.teleprompterKeepOpen]
    }

    var wordCount: Int {
        TeleprompterManager.words(in: Defaults[.teleprompterScript])
    }

    var maxOffset: CGFloat {
        max(0, contentHeight - lineHeight)
    }

    var progress: Double {
        maxOffset > 0 ? min(1, Double(offset / maxOffset)) : 0
    }

    /// Seconds left at the current speed.
    var timeLeft: TimeInterval {
        let wpm = max(1, Defaults[.teleprompterWPM])
        return Double(wordCount) * (1 - progress) / wpm * 60
    }

    static func words(in text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }

    // MARK: Controls

    func toggle() {
        if isPlaying || countdown != nil {
            pause()
            return
        }
        guard wordCount > 0 else { return }
        if offset >= maxOffset - 1 { offset = 0 }

        let seconds = Defaults[.teleprompterCountdown]
        guard seconds > 0 else {
            start()
            return
        }
        countdown = seconds
        countdownTask = Task { @MainActor [weak self] in
            for remaining in stride(from: seconds - 1, through: 0, by: -1) {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                if remaining == 0 {
                    self.countdown = nil
                    self.start()
                } else {
                    self.countdown = remaining
                }
            }
        }
    }

    func pause() {
        countdownTask?.cancel()
        countdownTask = nil
        countdown = nil
        isPlaying = false
        timer?.invalidate()
        timer = nil
        lastTick = nil
    }

    func restart() {
        pause()
        offset = 0
    }

    /// Jump by a number of lines (negative goes back).
    func nudge(lines: Int) {
        offset = min(maxOffset, max(0, offset + CGFloat(lines) * lineHeight))
    }

    func changeSpeed(by delta: Double) {
        Defaults[.teleprompterWPM] = min(260, max(40, Defaults[.teleprompterWPM] + delta))
        objectWillChange.send()
    }

    func changeFontSize(by delta: Double) {
        let keep = progress
        Defaults[.teleprompterFontSize] = min(40, max(12, Defaults[.teleprompterFontSize] + delta))
        // TeleprompterView re-measures on the next layout pass; keep the reading position.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.offset = CGFloat(keep) * self.maxOffset
        }
    }

    func pasteFromClipboard() {
        guard let text = NSPasteboard.general.string(forType: .string),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        Defaults[.teleprompterScript] = text
        restart()
    }

    // MARK: Scrolling

    private func start() {
        isPlaying = true
        lastTick = nil
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { _ in
            MainActor.assumeIsolated {
                TeleprompterManager.shared.tick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = lastTick.map { min(0.1, now - $0) } ?? 0
        lastTick = now

        let words = max(1, wordCount)
        let pointsPerWord = contentHeight / CGFloat(words)
        let wordsPerSecond = Defaults[.teleprompterWPM] / 60
        offset += CGFloat(dt * wordsPerSecond) * pointsPerWord

        if offset >= maxOffset {
            offset = maxOffset
            pause()
        }
    }
}
