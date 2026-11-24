// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Colors, sizes and controls for the to-do window. Values follow Super
/// Productivity's light and dark surface, ink and separator tokens.
enum TodoChrome {
    static let today = rgb(0x64, 0x95, 0xED)
    static let project = rgb(0x29, 0xA1, 0xAA)
    static let accent = rgb(0xFF, 0x40, 0x81)

    static let canvas = dynamic(NSColor(srgbRed: 0xF8 / 255, green: 0xF8 / 255, blue: 0xF7 / 255, alpha: 1),
                                NSColor(srgbRed: 0x13 / 255, green: 0x13 / 255, blue: 0x14 / 255, alpha: 1))
    static let card = dynamic(.white, NSColor(srgbRed: 36 / 255, green: 36 / 255, blue: 36 / 255, alpha: 1))
    static let raised = dynamic(.white, NSColor(srgbRed: 51 / 255, green: 51 / 255, blue: 51 / 255, alpha: 1))
    static let separator = dynamic(NSColor(srgbRed: 0xD0 / 255, green: 0xD0 / 255, blue: 0xD0 / 255, alpha: 1),
                                   NSColor(white: 1, alpha: 0.1))
    static let divider = dynamic(NSColor(white: 0, alpha: 0.12), NSColor(white: 1, alpha: 0.12))
    static let ink = dynamic(NSColor(srgbRed: 44 / 255, green: 44 / 255, blue: 44 / 255, alpha: 1),
                             NSColor(srgbRed: 230 / 255, green: 230 / 255, blue: 230 / 255, alpha: 1))
    static let inkStrong = dynamic(.black, .white)
    static let navText = dynamic(NSColor(srgbRed: 44 / 255, green: 44 / 255, blue: 44 / 255, alpha: 0.9),
                                 NSColor(srgbRed: 235 / 255, green: 235 / 255, blue: 235 / 255, alpha: 0.8))
    static let muted = dynamic(NSColor(srgbRed: 44 / 255, green: 44 / 255, blue: 44 / 255, alpha: 0.66),
                               NSColor(srgbRed: 235 / 255, green: 235 / 255, blue: 235 / 255, alpha: 0.65))
    static let hover = dynamic(NSColor(srgbRed: 205 / 255, green: 205 / 255, blue: 205 / 255, alpha: 0.35),
                               NSColor(white: 1, alpha: 0.05))
    static let selected = dynamic(NSColor(white: 0, alpha: 0.1), NSColor(white: 1, alpha: 0.1))
    static let inputBackground = dynamic(NSColor(white: 0, alpha: 0.04), NSColor(white: 1, alpha: 0.06))
    static let scrim = Color.black.opacity(0.32)
    static let taskShadow = Color.black.opacity(0.16)

    static let line: CGFloat = 1

    static func han(_ language: AppLanguage) -> Bool {
        switch language {
        case .zhHans, .zhTW, .zhHK, .ja, .ko: return true
        default: return false
        }
    }

    static func duration(_ seconds: TimeInterval, han: Bool) -> String {
        let minutes = max(0, Int((seconds / 60).rounded()))
        let hours = minutes / 60
        let rest = minutes % 60
        if han {
            if hours > 0 && rest > 0 { return "\(hours)小时\(rest)分" }
            if hours > 0 { return "\(hours)小时" }
            return "\(rest)分"
        }
        if hours > 0 && rest > 0 { return "\(hours)h \(rest)m" }
        if hours > 0 { return "\(hours)h" }
        return "\(rest)m"
    }

    static func clock(_ minute: Int) -> String {
        String(format: "%02d:%02d", minute / 60, minute % 60)
    }

    static func hourLabel(_ hour: Int) -> String {
        String(format: "%02d:00", hour)
    }

    static func color(_ hex: String) -> Color {
        var raw = hex
        if raw.hasPrefix("#") { raw.removeFirst() }
        guard raw.count == 6, let value = Int(raw, radix: 16) else { return project }
        return rgb((value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF)
    }

    static func acceptDrop(_ providers: [NSItemProvider], _ action: @escaping (UUID) -> Void) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadDataRepresentation(forTypeIdentifier: UTType.plainText.identifier) { data, _ in
            guard let data, let raw = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let id = UUID(uuidString: raw) else { return }
            DispatchQueue.main.async { action(id) }
        }
        return true
    }

    private static func rgb(_ red: Int, _ green: Int, _ blue: Int) -> Color {
        Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }

    private static func dynamic(_ light: NSColor, _ dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }
}

struct TodoDragHandle: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DragView: NSView {
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }
}

struct TodoTaskDrag: ViewModifier {
    var id: UUID
    func body(content: Content) -> some View {
        content.onDrag {
            let provider = NSItemProvider()
            let data = id.uuidString.data(using: .utf8)
            provider.registerDataRepresentation(forTypeIdentifier: UTType.plainText.identifier, visibility: .all) { completion in
                completion(data, nil)
                return nil
            }
            return provider
        }
    }
}

/// Material's outlined button: hairline border, tinted label, hover wash.
struct TodoStrokedButton: ButtonStyle {
    var tint: Color = TodoChrome.ink

    func makeBody(configuration: Configuration) -> some View {
        Hovering { hovering in
            configuration.label
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(tint)
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 6).fill(hovering || configuration.isPressed ? TodoChrome.hover : .clear))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(TodoChrome.divider))
                .contentShape(Rectangle())
                .modifier(TodoPressScale(pressed: configuration.isPressed))
        }
    }
}

/// Material's filled button.
struct TodoFilledButton: ButtonStyle {
    var tint: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: 6).fill(tint.opacity(configuration.isPressed ? 0.8 : 1)))
            .contentShape(Rectangle())
            .modifier(TodoPressScale(pressed: configuration.isPressed))
    }
}

/// Round icon button with the header's hover wash.
struct TodoIconButton: ButtonStyle {
    var size: CGFloat = 36
    var tint: Color = TodoChrome.muted

    func makeBody(configuration: Configuration) -> some View {
        Hovering { hovering in
            configuration.label
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(hovering ? TodoChrome.ink : tint)
                .frame(width: size, height: size)
                .background(Circle().fill(hovering || configuration.isPressed ? TodoChrome.hover : .clear))
                .contentShape(Circle())
                .modifier(TodoPressScale(pressed: configuration.isPressed))
        }
    }
}

struct Hovering<Content: View>: View {
    @State private var hovering = false
    @ViewBuilder var content: (Bool) -> Content

    var body: some View {
        content(hovering)
            .animation(TodoMotion.hover, value: hovering)
            .onHover { hovering = $0 }
    }
}

/// Super Productivity's motion tokens: 150 ms hover and 225 ms standard easing.
enum TodoMotion {
    static let hover = Animation.easeOut(duration: 0.15)
    static let standard = Animation.timingCurve(0.4, 0, 0.2, 1, duration: 0.225)
    static let enter = Animation.timingCurve(0, 0, 0.2, 1, duration: 0.225)
    static let check = Animation.spring(response: 0.28, dampingFraction: 0.62)

    static let overlay = AnyTransition.opacity
    static let card = AnyTransition.opacity.combined(with: .scale(scale: 0.97))
    static let dropDown = AnyTransition.opacity.combined(with: .offset(y: -12))
    static let panel = AnyTransition.move(edge: .trailing).combined(with: .opacity)
}

/// Shrinks a pressed control a little so every click has visible feedback.
struct TodoPressScale: ViewModifier {
    var pressed: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed ? 0.96 : 1)
            .animation(TodoMotion.hover, value: pressed)
    }
}
