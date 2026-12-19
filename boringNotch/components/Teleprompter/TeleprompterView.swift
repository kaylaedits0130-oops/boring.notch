//
//  TeleprompterView.swift
//  boringNotch
//
//  The Teleprompter tab of the open notch: centered, rounded text scrolling
//  past a soft reading band in the middle. One quiet row of controls (play,
//  speed, talk timer, time left) shows on hover or when paused. Scroll with
//  the trackpad or mouse wheel to move the text by hand.
//

import AppKit
import Defaults
import SwiftUI

private struct ScriptHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct TeleprompterView: View {
    @ObservedObject var manager = TeleprompterManager.shared
    @Default(.teleprompterScript) var script
    @Default(.teleprompterWPM) var wpm
    @Default(.teleprompterFontSize) var fontSize
    @State private var hovering = false
    @State private var scrollMonitor: Any?

    private var lineSpacing: CGFloat { CGFloat(fontSize) * 0.2 }

    private var lineHeight: CGFloat {
        let base = NSFont.systemFont(ofSize: CGFloat(fontSize), weight: .medium)
        let font = base.fontDescriptor.withDesign(.rounded)
            .flatMap { NSFont(descriptor: $0, size: CGFloat(fontSize)) } ?? base
        return ceil(font.ascender - font.descender + font.leading) + lineSpacing
    }

    private var isRunning: Bool { manager.isPlaying }
    private var showControls: Bool { hovering || !isRunning }

    var body: some View {
        VStack(spacing: 4) {
            if script.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                emptyState
            } else {
                scriptArea
            }
            controls
                .opacity(showControls ? 1 : 0)
                .animation(.easeInOut(duration: 0.25), value: showControls)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onHover { inside in
            hovering = inside
            inside ? installScrollMonitor() : removeScrollMonitor()
        }
        .onAppear { manager.lineHeight = lineHeight }
        .onDisappear { removeScrollMonitor() }
        .onChange(of: fontSize) { manager.lineHeight = lineHeight }
        .onChange(of: script) { manager.restart() }
    }

    // MARK: Script

    private var emptyState: some View {
        VStack(spacing: 8) {
            Text("Add your script in Settings › Teleprompter,\nor copy it and paste here.")
                .multilineTextAlignment(.center)
                .font(.system(.callout, design: .rounded))
                .foregroundStyle(.gray)
            Button("Paste") { manager.pasteFromClipboard() }
                .buttonStyle(PlainButtonStyle())
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.white.opacity(0.12)))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var scriptArea: some View {
        GeometryReader { geo in
            let readingLineY = max(0, (geo.size.height - lineHeight) / 2)

            ZStack(alignment: .top) {
                // Reading band in the middle
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.white.opacity(0.07))
                    .frame(height: lineHeight)
                    .offset(y: readingLineY - lineSpacing / 2)

                Text(script)
                    .font(.system(size: CGFloat(fontSize), weight: .medium, design: .rounded))
                    .lineSpacing(lineSpacing)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .background(
                        GeometryReader { textGeo in
                            Color.clear.preference(key: ScriptHeightKey.self, value: textGeo.size.height)
                        }
                    )
                    .offset(y: readingLineY - manager.offset)
                    .onPreferenceChange(ScriptHeightKey.self) { height in
                        manager.contentHeight = max(1, height)
                    }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
            .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.3),
                        .init(color: .black, location: 0.7),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .contentShape(Rectangle())
            .onTapGesture { manager.toggle() }
        }
    }

    // MARK: Controls

    private var controls: some View {
        HStack(spacing: 2) {
            iconButton(isRunning ? "pause.fill" : "play.fill", help: "Play / pause") { manager.toggle() }

            Spacer(minLength: 8)

            iconButton("minus", help: "Slower") { manager.changeSpeed(by: -5) }
            label("\(Int(wpm)) wpm")
            iconButton("plus", help: "Faster") { manager.changeSpeed(by: 5) }

            Spacer(minLength: 8)

            if let remaining = manager.goalRemaining {
                // Time goal set: count down to it, red once over
                HStack(spacing: 4) {
                    Image(systemName: "timer")
                        .font(.system(size: 10))
                    Text(remaining >= 0 ? clock(remaining) + " left" : clock(-remaining) + " over")
                        .font(.system(size: 11, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundStyle(remaining < 0 ? Color.red : (isRunning ? .white : .gray))
                .help("Time left before your time goal")
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "timer")
                        .font(.system(size: 10))
                        .foregroundStyle(.gray)
                    label(clock(manager.elapsed))
                        .foregroundStyle(isRunning ? .white : .gray)
                }
                .help("How long you've been talking")

                label("· " + clock(manager.timeLeft) + " left")
                    .padding(.leading, 4)
                    .help("Time left at this speed")
            }

            Spacer(minLength: 8)

            Text("made by kp")
                .font(.system(size: 9, design: .rounded))
                .foregroundStyle(.gray.opacity(0.6))
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.gray)
    }

    private func clock(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private func iconButton(_ icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11))
                .foregroundStyle(.gray)
                .frame(width: 26, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .help(help)
    }

    // MARK: Scroll by hand

    private func installScrollMonitor() {
        guard scrollMonitor == nil else { return }
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 10
            MainActor.assumeIsolated {
                TeleprompterManager.shared.scroll(by: -event.scrollingDeltaY * scale)
            }
            // Swallow it so the notch's scroll gestures don't also react
            return nil
        }
    }

    private func removeScrollMonitor() {
        if let monitor = scrollMonitor {
            NSEvent.removeMonitor(monitor)
            scrollMonitor = nil
        }
    }
}
