import SwiftUI

struct ClockTickMarksView: View {
    let radius: CGFloat

    var body: some View {
        ZStack {
            ForEach(0..<24) { index in
                Capsule()
                    .fill(index % 6 == 0 ? Color.primaryRed.opacity(0.6) : Color.gray.opacity(0.3))
                    .frame(width: index % 6 == 0 ? 4 : 2, height: index % 6 == 0 ? 18 : 10)
                    .offset(y: -radius)
                    .rotationEffect(.degrees(Double(index) / 24.0 * 360.0))
            }
        }
    }
}

struct MinuteTickMarksView: View {
    let radius: CGFloat

    var body: some View {
        ZStack {
            ForEach(0..<60) { index in
                Capsule()
                    .fill(Color.gray.opacity(index % 5 == 0 ? 0.4 : 0.2))
                    .frame(width: 1, height: index % 5 == 0 ? 12 : 6)
                    .offset(y: -radius)
                    .rotationEffect(.degrees(Double(index) / 60.0 * 360.0))
            }
        }
    }
}

struct MinuteLabelsView: View {
    let radius: CGFloat

    private let labels = [
        0: "12",
        3: "3",
        6: "6",
        9: "9"
    ]

    var body: some View {
        ZStack {
            ForEach(labels.keys.sorted(), id: \.self) { key in
                if let label = labels[key] {
                    Text(label)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .offset(y: -(radius - 20))
                        .rotationEffect(.degrees(Double(key) / 12.0 * 360.0))
                        .rotationEffect(.degrees(-Double(key) / 12.0 * 360.0))
                }
            }
        }
    }
}

struct RealTimeClockPointer: View {
    let currentTime: Date
    let clockRadius: CGFloat

    var body: some View {
        ZStack {
            // Hour hand
            ClockHandPath(length: clockRadius * 0.5, thickness: 4)
                .fill(Color.primaryRed.opacity(0.8))
                .rotationEffect(hourAngle)

            // Minute hand
            ClockHandPath(length: clockRadius * 0.75, thickness: 3)
                .fill(Color.primaryRed)
                .rotationEffect(minuteAngle)

            // Second hand
            SecondHandPath(length: clockRadius * 0.85)
                .fill(Color.orange)
                .rotationEffect(secondAngle)

            // Center circle
            Circle()
                .fill(Color.primaryRed)
                .frame(width: 10, height: 10)
        }
        .animation(.easeInOut(duration: 0.25), value: currentTime)
    }

    private var calendar: Calendar { Calendar.current }

    private var components: DateComponents {
        calendar.dateComponents([.hour, .minute, .second], from: currentTime)
    }

    private var hourAngle: Angle {
        let hours = Double(components.hour ?? 0) + Double(components.minute ?? 0) / 60.0
        return .degrees((hours / 12.0) * 360.0)
    }

    private var minuteAngle: Angle {
        let minutes = Double(components.minute ?? 0) + Double(components.second ?? 0) / 60.0
        return .degrees((minutes / 60.0) * 360.0)
    }

    private var secondAngle: Angle {
        let seconds = Double(components.second ?? 0)
        return .degrees((seconds / 60.0) * 360.0)
    }
}

struct ClockHandPath: Shape {
    let length: CGFloat
    let thickness: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()

        path.move(to: center)
        path.addRoundedRect(in: CGRect(
            x: center.x - thickness / 2,
            y: center.y - length,
            width: thickness,
            height: length
        ), cornerSize: CGSize(width: thickness / 2, height: thickness / 2))

        return path
    }
}

struct SecondHandPath: Shape {
    let length: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()

        path.move(to: center)
        path.addRect(CGRect(
            x: center.x - 1,
            y: center.y - length,
            width: 2,
            height: length
        ))

        return path
    }
}
