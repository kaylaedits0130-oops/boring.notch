//
//  TeleprompterView.swift
//  boringNotch
//
//  The Teleprompter tab of the open notch: the script scrolls up past a
//  highlighted reading line, with compact controls on the right.
//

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

    /// Distance from the top of the text area to the reading line.
    private let readingLineY: CGFloat = 10

    private var lineSpacing: CGFloat { CGFloat(fontSize) * 0.2 }

    private var lineHeight: CGFloat {
        let font = NSFont.systemFont(ofSize: CGFloat(fontSize), weight: .semibold)
        return ceil(font.ascender - font.descender + font.leading) + lineSpacing
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            scriptArea
            controls
                .frame(width: 132)
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { manager.lineHeight = lineHeight }
        .onChange(of: fontSize) { manager.lineHeight = lineHeight }
        .onChange(of: script) { manager.restart() }
    }

    // MARK: Script

    @ViewBuilder
    private var scriptArea: some View {
        if script.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "text.alignleft")
                    .font(.title2)
                    .foregroundStyle(.gray)
                Text("Copy your script, then press Paste.\nOr write it in Settings › Teleprompter.")
                    .multilineTextAlignment(.center)
                    .font(.callout)
                    .foregroundStyle(.gray)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                // Reading line
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.effectiveAccent.opacity(0.18))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(Color.effectiveAccent)
                            .frame(width: 3)
                    }
                    .frame(height: lineHeight)
                    .offset(y: readingLineY - lineSpacing / 2)

                Text(script)
                    .font(.system(size: CGFloat(fontSize), weight: .semibold))
                    .lineSpacing(lineSpacing)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 10)
                    .background(
                        GeometryReader { geo in
                            Color.clear.preference(key: ScriptHeightKey.self, value: geo.size.height)
                        }
                    )
                    .offset(y: readingLineY - manager.offset)
                    .onPreferenceChange(ScriptHeightKey.self) { height in
                        manager.contentHeight = max(1, height)
                    }

                if let count = manager.countdown {
                    Text("\(count)")
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.effectiveAccent)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.black.opacity(0.6))
                        .transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0),
                        .init(color: .black, location: 0.7),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .contentShape(Rectangle())
            .onTapGesture { manager.toggle() }
            .animation(.smooth(duration: 0.2), value: manager.countdown)
            }
        }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 6) {
            Button {
                manager.toggle()
            } label: {
                Label(manager.isPlaying || manager.countdown != nil ? "Pause" : "Play",
                      systemImage: manager.isPlaying || manager.countdown != nil ? "pause.fill" : "play.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 28)
                    .background(Capsule().fill(Color.effectiveAccent))
                    .foregroundStyle(.white)
            }
            .buttonStyle(PlainButtonStyle())

            HStack(spacing: 4) {
                smallButton("minus", help: "Slower") { manager.changeSpeed(by: -5) }
                VStack(spacing: 0) {
                    Text("\(Int(wpm))").font(.system(size: 13, weight: .bold)).monospacedDigit()
                    Text("wpm").font(.system(size: 9)).foregroundStyle(.gray)
                }
                .frame(maxWidth: .infinity)
                smallButton("plus", help: "Faster") { manager.changeSpeed(by: 5) }
            }

            HStack(spacing: 4) {
                smallButton("textformat.size.smaller", help: "Smaller text") { manager.changeFontSize(by: -2) }
                smallButton("chevron.up", help: "Back a line") { manager.nudge(lines: -1) }
                smallButton("chevron.down", help: "Ahead a line") { manager.nudge(lines: 1) }
                smallButton("textformat.size.larger", help: "Bigger text") { manager.changeFontSize(by: 2) }
            }

            HStack(spacing: 4) {
                smallButton("backward.end.fill", help: "Back to the start") { manager.restart() }
                smallButton("doc.on.clipboard", help: "Paste script from clipboard") { manager.pasteFromClipboard() }
                smallButton("square.and.pencil", help: "Edit script in Settings") {
                    DispatchQueue.main.async { SettingsWindowController.shared.showWindow() }
                }
            }

            VStack(spacing: 2) {
                GeometryReader { geo in
                    Capsule().fill(Color.white.opacity(0.15))
                        .overlay(alignment: .leading) {
                            Capsule().fill(Color.effectiveAccent)
                                .frame(width: geo.size.width * manager.progress)
                        }
                }
                .frame(height: 4)
                Text(timeLeftText + " left")
                    .font(.system(size: 10))
                    .foregroundStyle(.gray)
                    .monospacedDigit()
            }
        }
        .foregroundStyle(.white)
    }

    private var timeLeftText: String {
        let s = Int(manager.timeLeft.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private func smallButton(_ icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 22)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.1)))
        }
        .buttonStyle(PlainButtonStyle())
        .help(help)
    }
}
