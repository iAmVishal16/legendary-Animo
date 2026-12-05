//
//  GlassSheetFlowView.swift
//  legendary-Animo
//
//  Created by Vishal Paliwal on 05/12/26.
//

/// A floating glass bottom sheet that morphs between the steps of a short flow.
/// Demo flow: set up a focus session (duration dial -> soundscape -> start).
import SwiftUI

// MARK: - Flow model

private enum FocusStep: Int, CaseIterable {
    case duration, sound, launch

    var title: String {
        switch self {
        case .duration: return "Set your focus time"
        case .sound: return "Pick a soundscape"
        case .launch: return "Ready when you are"
        }
    }

    var subtitle: String {
        switch self {
        case .duration: return "Drag the arc to choose a length."
        case .sound: return "Swipe to hear what fits the mood."
        case .launch: return "Notifications stay quiet until you finish."
        }
    }

    var cta: String {
        switch self {
        case .duration: return "Continue"
        case .sound: return "Use this sound"
        case .launch: return "Start session"
        }
    }

    /// The sheet animates between these heights as the step changes.
    var contentHeight: CGFloat {
        switch self {
        case .duration: return 196
        case .sound: return 132
        case .launch: return 176
        }
    }
}

private struct Soundscape: Identifiable {
    let id: Int
    let name: String
    let detail: String
    let symbol: String

    static let all: [Soundscape] = [
        Soundscape(id: 0, name: "Soft rain", detail: "Steady drizzle on a window", symbol: "cloud.rain.fill"),
        Soundscape(id: 1, name: "Pine forest", detail: "Wind, birds and distant water", symbol: "tree.fill"),
        Soundscape(id: 2, name: "Night tide", detail: "Slow waves on a quiet shore", symbol: "water.waves"),
        Soundscape(id: 3, name: "Fireside", detail: "Low crackle, no melody", symbol: "flame.fill")
    ]
}

/// Monochrome theme: every highlight is white, hierarchy comes from opacity alone.
private let sheetAccent = Color.white

// MARK: - Demo screen

struct GlassSheetFlowView: View {
    @State private var isPresented = false
    @State private var step: FocusStep = .duration
    @State private var movingForward = true
    @State private var minutes = 25
    @State private var soundIndex = 0
    @State private var dragOffset: CGFloat = 0
    @State private var isStarting = false
    @State private var didStart = false
    @State private var ringProgress: CGFloat = 0

    private let sheetSpring = Animation.spring(response: 0.5, dampingFraction: 0.86)

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()

            BackdropScreen(minutes: minutes) { present() }
                .blur(radius: isPresented ? 14 : 0)
                .opacity(isPresented ? 0.45 : 1)
                .allowsHitTesting(!isPresented)

            if isPresented {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .onTapGesture { dismiss() }
                    .transition(.opacity)
                    .zIndex(1)

                sheet
                    .offset(y: dragOffset)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(2)
            }
        }
        .environment(\.colorScheme, .dark)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { present() }
        }
    }

    // MARK: Sheet

    private var sheet: some View {
        VStack(spacing: 0) {
            header
            StepProgressBar(current: step.rawValue, total: FocusStep.allCases.count)
                .padding(.top, 14)

            ZStack {
                switch step {
                case .duration:
                    ArcDial(minutes: $minutes)
                        .transition(stepTransition)
                case .sound:
                    SoundscapePager(selection: $soundIndex)
                        .transition(stepTransition)
                case .launch:
                    LaunchSummary(
                        minutes: minutes,
                        sound: Soundscape.all[soundIndex],
                        ringProgress: ringProgress,
                        didStart: didStart
                    )
                    .transition(stepTransition)
                }
            }
            .frame(height: step.contentHeight)
            .frame(maxWidth: .infinity)
            .clipped()
            .padding(.top, 10)

            footer
                .padding(.top, 14)
        }
        .padding(20)
        .background(GlassPanel())
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(step.title)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                Text(step.subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.45))
            }
            .id(step)
            .transition(.opacity)

            Spacer(minLength: 0)

            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(.white.opacity(0.08)))
                    .overlay(Circle().strokeBorder(.white.opacity(0.1), lineWidth: 1))
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Close")
        }
        // Dragging the header pulls the sheet down; the content keeps its own gestures.
        .contentShape(Rectangle())
        .gesture(
            DragGesture()
                .onChanged { value in
                    let y = value.translation.height
                    dragOffset = y > 0 ? y : y / 6
                }
                .onEnded { value in
                    if value.translation.height > 110 || value.predictedEndTranslation.height > 260 {
                        dismiss()
                    } else {
                        withAnimation(sheetSpring) { dragOffset = 0 }
                    }
                }
        )
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if step != .duration && !isStarting {
                Button { goBack() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(.white.opacity(0.08)))
                        .overlay(Circle().strokeBorder(.white.opacity(0.1), lineWidth: 1))
                }
                .buttonStyle(PressScaleStyle())
                .transition(.scale(scale: 0.5).combined(with: .opacity))
                .accessibilityLabel("Back")
            }

            Button { advance() } label: {
                Text(didStart ? "Enjoy your session" : (isStarting ? "Starting…" : step.cta))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: [.white, Color(white: 0.78)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    )
                    .contentTransition(.opacity)
            }
            .buttonStyle(PressScaleStyle())
            .disabled(isStarting)
        }
    }

    private var stepTransition: AnyTransition {
        let inEdge: CGFloat = movingForward ? 40 : -40
        return .asymmetric(
            insertion: .offset(x: inEdge).combined(with: .opacity),
            removal: .offset(x: -inEdge).combined(with: .opacity)
        )
    }

    // MARK: Actions

    private func present() {
        guard !isPresented else { return }
        step = .duration
        isStarting = false
        didStart = false
        ringProgress = 0
        dragOffset = 0
        withAnimation(sheetSpring) { isPresented = true }
    }

    private func dismiss() {
        withAnimation(sheetSpring) { isPresented = false }
    }

    private func goBack() {
        guard let previous = FocusStep(rawValue: step.rawValue - 1) else { return }
        movingForward = false
        HapticFeedback.lightImpact()
        withAnimation(sheetSpring) { step = previous }
    }

    private func advance() {
        if let next = FocusStep(rawValue: step.rawValue + 1) {
            movingForward = true
            HapticFeedback.lightImpact()
            withAnimation(sheetSpring) { step = next }
            return
        }

        // Last step: fill the ring, confirm, then close.
        HapticFeedback.mediumImpact()
        withAnimation(sheetSpring) { isStarting = true }
        withAnimation(.easeInOut(duration: 1.3)) { ringProgress = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.35) {
            guard isPresented, isStarting else { return }
            HapticFeedback.notificationSuccess()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { didStart = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
            guard isPresented, didStart else { return }
            dismiss()
        }
    }
}

// MARK: - Sheet chrome

private struct GlassPanel: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 34, style: .continuous)
        shape
            .fill(
                LinearGradient(
                    colors: [Color(white: 0.17), Color(white: 0.07)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .opacity(0.94)
            )
            .background(.ultraThinMaterial, in: shape)
            .overlay(
                shape.fill(
                    LinearGradient(
                        colors: [.white.opacity(0.06), .white.opacity(0.0)],
                        startPoint: .top,
                        endPoint: .center
                    )
                )
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.22), .white.opacity(0.04)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            )
            .shadow(color: .black.opacity(0.6), radius: 30, y: 16)
    }
}

private struct StepProgressBar: View {
    let current: Int
    let total: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { index in
                Capsule()
                    .fill(index <= current ? Color.white.opacity(0.9) : Color.white.opacity(0.12))
                    .frame(height: 3)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(current + 1) of \(total)")
    }
}

private struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Step 1: arc dial

private struct ArcDial: View {
    @Binding var minutes: Int
    @State private var fraction: Double = 0

    private let lower = 5
    private let upper = 90
    private let stepSize = 5
    private var stepCount: Int { (upper - lower) / stepSize }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let size = geo.size
                let radius = min(size.width / 2 - 20, size.height - 30)
                let center = CGPoint(x: size.width / 2, y: size.height - 14)

                ZStack {
                    ticks(center: center, radius: radius)

                    Circle()
                        .trim(from: 0, to: 0.5)
                        .stroke(.white.opacity(0.08), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(180))
                        .frame(width: radius * 2, height: radius * 2)
                        .position(center)

                    Circle()
                        .trim(from: 0, to: 0.5 * fraction)
                        .stroke(
                            LinearGradient(
                                colors: [sheetAccent.opacity(0.35), sheetAccent],
                                startPoint: .trailing,
                                endPoint: .leading
                            ),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round)
                        )
                        .rotationEffect(.degrees(180))
                        .frame(width: radius * 2, height: radius * 2)
                        .position(center)

                    Circle()
                        .fill(.white)
                        .frame(width: 24, height: 24)
                        .shadow(color: .white.opacity(0.35), radius: 8)
                        .position(point(on: center, radius: radius, fraction: fraction))

                    VStack(spacing: -2) {
                        Text("\(minutes)")
                            .font(.system(size: 54, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .contentTransition(.numericText(value: Double(minutes)))
                            .animation(.snappy(duration: 0.25), value: minutes)
                        Text("minutes")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                    .position(x: center.x, y: center.y - 36)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in update(to: value.location, center: center) }
                        .onEnded { _ in
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                fraction = dialFraction(for: minutes)
                            }
                        }
                )
            }
            .frame(height: 150)

            Label(hint, systemImage: "sparkles")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.45))
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.2), value: hint)
        }
        .onAppear { fraction = dialFraction(for: minutes) }
        .accessibilityElement()
        .accessibilityLabel("Focus time")
        .accessibilityValue("\(minutes) minutes")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: set(minutes + stepSize)
            case .decrement: set(minutes - stepSize)
            @unknown default: break
            }
        }
    }

    private var hint: String {
        switch minutes {
        case ..<20: return "A quick sprint"
        case ..<50: return "Classic deep-work block"
        default: return "Long haul, plan a break after"
        }
    }

    private func ticks(center: CGPoint, radius: CGFloat) -> some View {
        Canvas { context, _ in
            for index in 0...stepCount {
                let value = lower + index * stepSize
                let isMajor = value % 15 == 0
                let angle = Double.pi + Double(index) / Double(stepCount) * Double.pi
                let outer = radius - 14
                let inner = outer - (isMajor ? 10 : 5)
                var path = Path()
                path.move(to: CGPoint(x: center.x + CGFloat(cos(angle)) * outer,
                                      y: center.y + CGFloat(sin(angle)) * outer))
                path.addLine(to: CGPoint(x: center.x + CGFloat(cos(angle)) * inner,
                                         y: center.y + CGFloat(sin(angle)) * inner))
                let active = value <= minutes
                context.stroke(
                    path,
                    with: .color(.white.opacity(active ? (isMajor ? 0.7 : 0.4) : 0.14)),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
                )
            }
        }
        .allowsHitTesting(false)
    }

    private func point(on center: CGPoint, radius: CGFloat, fraction: Double) -> CGPoint {
        let angle = Double.pi + fraction * Double.pi
        return CGPoint(x: center.x + CGFloat(cos(angle)) * radius,
                       y: center.y + CGFloat(sin(angle)) * radius)
    }

    private func dialFraction(for minutes: Int) -> Double {
        Double(minutes - lower) / Double(upper - lower)
    }

    private func update(to location: CGPoint, center: CGPoint) {
        let dx = Double(location.x - center.x)
        let dy = Double(location.y - center.y)
        let raw: Double
        if dy >= 0 {
            // Below the dial's baseline: pin to the nearest end.
            raw = dx < 0 ? 0 : 1
        } else {
            raw = (atan2(dy, dx) + Double.pi) / Double.pi
        }
        fraction = min(max(raw, 0), 1)
        set(lower + Int((fraction * Double(stepCount)).rounded()) * stepSize)
    }

    private func set(_ newValue: Int) {
        let clamped = min(max(newValue, lower), upper)
        guard clamped != minutes else { return }
        minutes = clamped
        HapticFeedback.selectionChanged()
    }
}

// MARK: - Step 2: soundscape pager

private struct SoundscapePager: View {
    @Binding var selection: Int

    var body: some View {
        VStack(spacing: 14) {
            TabView(selection: $selection) {
                ForEach(Soundscape.all) { sound in
                    SoundscapeCard(sound: sound, isActive: selection == sound.id)
                        .padding(.horizontal, 2)
                        .tag(sound.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 96)

            HStack(spacing: 6) {
                ForEach(Soundscape.all) { sound in
                    Capsule()
                        .fill(.white.opacity(selection == sound.id ? 0.9 : 0.22))
                        .frame(width: selection == sound.id ? 18 : 6, height: 6)
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.75), value: selection)
        }
        .onChange(of: selection) { _, _ in
            HapticFeedback.selectionChanged()
        }
    }
}

private struct SoundscapeCard: View {
    let sound: Soundscape
    let isActive: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: sound.symbol)
                .font(.system(size: 22))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: 56, height: 56)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.white.opacity(0.1))
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(sound.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                Text(sound.detail)
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.45))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            EqualizerBars(isActive: isActive)
                .frame(width: 26, height: 24)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.white.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 1)
        )
    }
}

private struct EqualizerBars: View {
    let isActive: Bool

    var body: some View {
        TimelineView(.animation(paused: !isActive)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(0..<4, id: \.self) { index in
                        Capsule()
                            .fill(Color.white.opacity(isActive ? 0.85 : 0.25))
                            .frame(height: barHeight(index: index, time: time, available: geo.size.height))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .accessibilityHidden(true)
    }

    private func barHeight(index: Int, time: TimeInterval, available: CGFloat) -> CGFloat {
        guard isActive else { return max(3, available * 0.2) }
        let offset = Double(index)
        let speed: Double = 3.2 + offset * 0.9
        let wave: Double = (sin(time * speed + offset * 1.7) + 1) / 2
        let level: Double = 0.25 + 0.75 * wave
        return max(3, available * CGFloat(level))
    }
}

// MARK: - Step 3: summary + launch ring

private struct LaunchSummary: View {
    let minutes: Int
    let sound: Soundscape
    let ringProgress: CGFloat
    let didStart: Bool

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.08), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: ringProgress)
                    .stroke(sheetAccent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: .white.opacity(0.25), radius: 6)

                if didStart {
                    Image(systemName: "checkmark")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(sheetAccent)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                } else {
                    VStack(spacing: -2) {
                        Text("\(minutes)")
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundStyle(.white)
                        Text("min")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .frame(width: 112, height: 112)

            HStack(spacing: 8) {
                SummaryChip(symbol: "timer", text: "\(minutes) min")
                SummaryChip(symbol: sound.symbol, text: sound.name)
                SummaryChip(symbol: "moon.fill", text: "Do not disturb")
            }
        }
    }
}

private struct SummaryChip: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(Capsule().fill(.white.opacity(0.07)))
        .overlay(Capsule().strokeBorder(.white.opacity(0.08), lineWidth: 1))
    }
}

// MARK: - Backdrop (the "app" behind the sheet)

private struct BackdropScreen: View {
    let minutes: Int
    let onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Circle()
                    .fill(.white.opacity(0.2))
                    .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Good evening")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.5))
                    Text("Today's focus")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                }
                Spacer()
            }

            HStack(spacing: 12) {
                statCard(title: "Sessions", value: "3")
                statCard(title: "Minutes", value: "85")
            }

            ForEach(0..<3, id: \.self) { index in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(.white.opacity(0.08))
                        .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 7) {
                        Capsule().fill(.white.opacity(0.22))
                            .frame(width: CGFloat(150 - index * 22), height: 9)
                        Capsule().fill(.white.opacity(0.1))
                            .frame(width: CGFloat(96 + index * 18), height: 7)
                    }
                    Spacer()
                }
                .accessibilityHidden(true)
            }

            Spacer()

            Button(action: onOpen) {
                Label("New focus session · \(minutes) min", systemImage: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(Capsule().fill(.white.opacity(0.1)))
                    .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 1))
            }
            .buttonStyle(PressScaleStyle())
        }
        .padding(.horizontal, 22)
        .padding(.top, 24)
        .padding(.bottom, 20)
    }

    private func statCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.45))
            Text(value)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.white.opacity(0.06))
        )
    }
}

#Preview {
    GlassSheetFlowView()
}
