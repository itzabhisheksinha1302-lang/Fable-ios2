import SwiftUI

/// Native iOS 15 Liquid Glass virtual graph card supporting bar, line, and progress ring charts.
struct FableChartCard: View {
    let chart: FableChartData

    private var maxValue: Double {
        max(chart.points.map(\.value).max() ?? 1, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(chart.title)
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundColor(.primary)
                if let sub = chart.subtitle, !sub.isEmpty {
                    Text(sub)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }

            switch chart.kind.lowercased() {
            case "line":
                lineChart
            case "rings":
                ringsChart
            default:
                barChart
            }
        }
        .padding(16)
        .fableGlass(radius: 24)
    }

    private var barChart: some View {
        HStack(alignment: .bottom, spacing: 10) {
            ForEach(chart.points) { point in
                VStack(spacing: 6) {
                    Text(formatNumber(point.value))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.secondary)
                        .monospacedDigit()

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [FablePalette.blueDark, FablePalette.blue],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: max(12, CGFloat(point.value / maxValue) * 110))

                    Text(point.label)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 156, alignment: .bottom)
    }

    private var lineChart: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let pts = chart.points
                let count = max(pts.count, 1)
                Path { path in
                    for (idx, pt) in pts.enumerated() {
                        let x = count == 1 ? geo.size.width / 2 : geo.size.width * CGFloat(idx) / CGFloat(count - 1)
                        let y = geo.size.height - (CGFloat(pt.value / maxValue) * (geo.size.height - 16)) - 8
                        if idx == 0 { path.move(to: CGPoint(x: x, y: y)) }
                        else { path.addLine(to: CGPoint(x: x, y: y)) }
                    }
                }
                .stroke(FablePalette.blue, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                ForEach(Array(pts.enumerated()), id: \.offset) { idx, pt in
                    let x = count == 1 ? geo.size.width / 2 : geo.size.width * CGFloat(idx) / CGFloat(count - 1)
                    let y = geo.size.height - (CGFloat(pt.value / maxValue) * (geo.size.height - 16)) - 8
                    Circle()
                        .fill(FablePalette.blue)
                        .frame(width: 8, height: 8)
                        .position(x: x, y: y)
                }
            }
            .frame(height: 110)

            HStack {
                ForEach(chart.points) { pt in
                    Text(pt.label)
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var ringsChart: some View {
        HStack(spacing: 14) {
            ForEach(Array(chart.points.prefix(3).enumerated()), id: \.offset) { idx, point in
                let progress = min(max(point.value / maxValue, 0.05), 1.0)
                let ringColor: Color = idx == 0 ? .cyan : (idx == 1 ? .green : FablePalette.blue)
                VStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .stroke(Color.primary.opacity(0.10), lineWidth: 6)
                        Circle()
                            .trim(from: 0, to: progress)
                            .stroke(ringColor, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Text(formatNumber(point.value))
                            .font(.system(size: 15, weight: .bold))
                            .monospacedDigit()
                    }
                    .frame(width: 66, height: 66)

                    Text(point.label)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func formatNumber(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }
}
