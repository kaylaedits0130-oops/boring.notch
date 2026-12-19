//
//  Constants.swift
//  boringNotch
//
//  Created by Richard Kunkli on 16/08/2024.
//

import KeyboardShortcuts
import SwiftUI

extension KeyboardShortcuts.Name {
    static let clipboardHistoryPanel = Self("clipboardHistoryPanel", default: .init(.c, modifiers: [.shift, .command]))
    static let toggleMicrophone = Self("toggleMicrophone", default: .init(.f5, modifiers: [.function]))
    static let decreaseBacklight = Self("decreaseBacklight", default: .init(.f1, modifiers: [.command]))
    static let increaseBacklight = Self("increaseBacklight", default: .init(.f2, modifiers: [.command]))
    static let toggleSneakPeek = Self("toggleSneakPeek", default: .init(.h, modifiers: [.command, .shift]))
    static let toggleNotchOpen = Self("toggleNotchOpen", default: .init(.i, modifiers: [.command, .shift]))
    static let teleprompterPlayPause = Self("teleprompterPlayPause", default: .init(.p, modifiers: [.command, .shift, .option]))
    static let teleprompterFaster = Self("teleprompterFaster", default: .init(.upArrow, modifiers: [.command, .shift, .option]))
    static let teleprompterSlower = Self("teleprompterSlower", default: .init(.downArrow, modifiers: [.command, .shift, .option]))
    static let teleprompterBack = Self("teleprompterBack", default: .init(.leftArrow, modifiers: [.command, .shift, .option]))
    static let teleprompterAhead = Self("teleprompterAhead", default: .init(.rightArrow, modifiers: [.command, .shift, .option]))
}
