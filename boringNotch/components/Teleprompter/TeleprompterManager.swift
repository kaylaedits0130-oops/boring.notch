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
    @Published var offset: CGFloat = 0
    /// Time spent scrolling since the last restart: how long you've been talking.
    @Published private(set) var elapsed: TimeInterval = 0

    /// Height of the rendered script and of one line, reported by TeleprompterView.
    var contentHeight: CGFloat = 1
    var lineHeight: CGFloat = 20

    /// True for a moment after each hand scroll, so the notch's own
    /// scroll-to-close gesture doesn't shut it mid-scroll.
    private var isScrollingByHand = false
    private var handScrollEnd: Task<Void, Never>?

    private var timer: Timer?
    private var lastTick: CFTimeInterval?

    private init() {}

    // MARK: Derived values

    /// While true, BoringViewModel.close() leaves the notch open.
    var holdsNotchOpen: Bool {
        (isPlaying && Defaults[.teleprompterKeepOpen]) || isScrollingByHand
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

    /// Seconds left before the time goal (negative once over), or nil with no goal.
    var goalRemaining: TimeInterval? {
        let goal = Defaults[.teleprompterGoal]
        return goal > 0 ? TimeInterval(goal) - elapsed : nil
    }

    /// Set the reading speed so the whole script takes the time goal.
    func fitSpeedToGoal() {
        let goal = Defaults[.teleprompterGoal]
        let words = wordCount
        guard goal > 0, words > 0 else { return }
        let wpm = Double(words) / (Double(goal) / 60)
        Defaults[.teleprompterWPM] = min(260, max(40, (wpm / 5).rounded() * 5))
        objectWillChange.send()
    }

    static func words(in text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }

    // MARK: Controls

    func toggle() {
        if isPlaying {
            pause()
            return
        }
        guard wordCount > 0 else { return }
        if offset >= maxOffset - 1 { offset = 0 }
        start()
    }

    func pause() {
        isPlaying = false
        timer?.invalidate()
        timer = nil
        lastTick = nil
    }

    func restart() {
        pause()
        offset = 0
        elapsed = 0
    }

    /// Jump by a number of lines (negative goes back).
    func nudge(lines: Int) {
        offset = min(maxOffset, max(0, offset + CGFloat(lines) * lineHeight))
    }

    /// Move the text by hand, e.g. from the trackpad or mouse wheel.
    func scroll(by points: CGFloat) {
        offset = min(maxOffset, max(0, offset + points))
        isScrollingByHand = true
        handScrollEnd?.cancel()
        handScrollEnd = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self?.isScrollingByHand = false
        }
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
        fitSpeedToGoal()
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
        elapsed += dt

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
