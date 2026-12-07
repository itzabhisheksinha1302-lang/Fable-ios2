import SwiftUI
import UIKit

/// Native iOS 15 Liquid Glass virtual graph card supporting bar, line, and progress ring charts.
struct FableChartCard: View {
    let chart: FableChartData
    @State private var showingEquationSheet = false

    private var isEquationPlot: Bool {
        chart.kind.lowercased() == "equation" || chart.equation != nil
    }

    private var maxValue: Double {
        max(chart.points.map(\.value).max() ?? 1, 1)
    }

    var body: some View {
        if isEquationPlot {
            equationInlineCard
                .sheet(isPresented: $showingEquationSheet) {
                    FableEquationGraphSheet(initialTitle: chart.title, initialPoints: chart.points)
                }
        } else {
            standardChartCard
        }
    }

    private var equationInlineCard: some View {
        Button {
            FableHaptics.light()
            showingEquationSheet = true
        } label: {
            HStack(spacing: 14) {
                FableCoordinateGridView(points: chart.points, showTicks: false, showIntercepts: false)
                    .frame(width: 70, height: 64)
                    .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))

                Text(chart.title)
                    .font(.system(size: 16, weight: .medium, design: .serif))
                    .foregroundColor(.primary)
                    .lineLimit(2)

                Spacer()

                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(width: 34, height: 34)
                    .fableGlassCircle()
            }
            .padding(10)
            .fableGlass(radius: 22)
        }
        .buttonStyle(FablePressStyle())
    }

    private var standardChartCard: some View {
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


/// Renders a crisp X/Y coordinate grid with plotted curve & intercept dots.
private struct FableCoordinateGridView: View {
    let points: [ChartPoint]
    var showTicks: Bool = true
    var showIntercepts: Bool = true
    var xRange: ClosedRange<Double> = -1.5...4.5
    var yRange: ClosedRange<Double> = -1.5...3.5

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let xSpan = max(0.001, xRange.upperBound - xRange.lowerBound)
            let ySpan = max(0.001, yRange.upperBound - yRange.lowerBound)

            let toX: (Double) -> CGFloat = { x in CGFloat((x - xRange.lowerBound) / xSpan) * w }
            let toY: (Double) -> CGFloat = { y in h - CGFloat((y - yRange.lowerBound) / ySpan) * h }

            ZStack {
                Canvas { context, size in
                    // Grid lines
                    let xStep = 0.5
                    var gx = ceil(xRange.lowerBound / xStep) * xStep
                    while gx <= xRange.upperBound {
                        let px = toX(gx)
                        var p = Path()
                        p.move(to: CGPoint(x: px, y: 0))
                        p.addLine(to: CGPoint(x: px, y: size.height))
                        let isAxis = abs(gx) < 0.001
                        context.stroke(p, with: .color(isAxis ? .secondary.opacity(0.55) : .secondary.opacity(0.16)), lineWidth: isAxis ? 1.2 : 0.6)
                        gx += xStep
                    }

                    let yStep = 0.5
                    var gy = ceil(yRange.lowerBound / yStep) * yStep
                    while gy <= yRange.upperBound {
                        let py = toY(gy)
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: py))
                        p.addLine(to: CGPoint(x: size.width, y: py))
                        let isAxis = abs(gy) < 0.001
                        context.stroke(p, with: .color(isAxis ? .secondary.opacity(0.55) : .secondary.opacity(0.16)), lineWidth: isAxis ? 1.2 : 0.6)
                        gy += yStep
                    }

                    // Plotted curve extended across viewport if 2+ numeric points
                    let numericPts: [(Double, Double)] = points.compactMap { pt in
                        guard let x = Double(pt.label.trimmingCharacters(in: .whitespaces)) else { return nil }
                        return (x, pt.value)
                    }.sorted { $0.0 < $1.0 }

                    if numericPts.count >= 2 {
                        var curve = Path()
                        if numericPts.count == 2 {
                            let (x1, y1) = numericPts[0]
                            let (x2, y2) = numericPts[1]
                            let dx = x2 - x1
                            if abs(dx) > 0.0001 {
                                let slope = (y2 - y1) / dx
                                let yStart = y1 + slope * (xRange.lowerBound - x1)
                                let yEnd = y1 + slope * (xRange.upperBound - x1)
                                curve.move(to: CGPoint(x: toX(xRange.lowerBound), y: toY(yStart)))
                                curve.addLine(to: CGPoint(x: toX(xRange.upperBound), y: toY(yEnd)))
                            }
                        } else {
                            for (idx, pt) in numericPts.enumerated() {
                                let cg = CGPoint(x: toX(pt.0), y: toY(pt.1))
                                if idx == 0 { curve.move(to: cg) } else { curve.addLine(to: cg) }
                            }
                        }
                        context.stroke(curve, with: .color(FablePalette.blue), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))

                        if showIntercepts {
                            for pt in numericPts {
                                let center = CGPoint(x: toX(pt.0), y: toY(pt.1))
                                let rect = CGRect(x: center.x - 4.5, y: center.y - 4.5, width: 9, height: 9)
                                context.fill(Path(ellipseIn: rect), with: .color(.white))
                                context.stroke(Path(ellipseIn: rect), with: .color(FablePalette.blue), lineWidth: 2)
                            }
                        }
                    } else {
                        // Fallback diagonal line
                        var fallback = Path()
                        fallback.move(to: CGPoint(x: w * 0.12, y: h * 0.15))
                        fallback.addLine(to: CGPoint(x: w * 0.88, y: h * 0.85))
                        context.stroke(fallback, with: .color(FablePalette.blue), lineWidth: 2.2)
                    }
                }

                if showTicks {
                    // X-axis tick labels
                    let xTicks = [-1.0, -0.5, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0]
                    ForEach(xTicks, id: \.self) { tx in
                        if tx >= xRange.lowerBound && tx <= xRange.upperBound {
                            Text(tx.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(tx)) : String(tx))
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(.secondary)
                                .position(x: toX(tx), y: min(h - 10, max(12, toY(0) + 12)))
                        }
                    }

                    // Y-axis tick labels
                    let yTicks = [-4.0, -3.0, -2.0, -1.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0]
                    ForEach(yTicks, id: \.self) { ty in
                        if ty >= yRange.lowerBound && ty <= yRange.upperBound {
                            Text(ty.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(ty)) : String(ty))
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(.secondary)
                                .position(x: max(14, min(w - 14, toX(0) - 14)), y: toY(ty))
                        }
                    }
                }
            }
        }
    }
}

/// Full interactive coordinate graph sheet matching Screenshot_20261206-184344.jpg & 184350.jpg.
private struct FableEquationGraphSheet: View {
    let initialTitle: String
    let initialPoints: [ChartPoint]

    @Environment(\.dismiss) private var dismiss
    @State private var isFullHeight = false
    @State private var isVisible = true
    @State private var zoomScale: Double = 1.0

    private var xRange: ClosedRange<Double> { (-1.5 * zoomScale)...(4.5 * zoomScale) }
    private var yRange: ClosedRange<Double> {
        isFullHeight ? (-4.5 * zoomScale)...(5.5 * zoomScale) : (-1.2 * zoomScale)...(3.5 * zoomScale)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())

                Spacer()

                Button {
                    withAnimation(FableMotion.bouncy) {
                        isFullHeight.toggle()
                    }
                } label: {
                    Image(systemName: isFullHeight ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            ZStack(alignment: .bottomTrailing) {
                FableCoordinateGridView(
                    points: isVisible ? initialPoints : [],
                    showTicks: true,
                    showIntercepts: isVisible,
                    xRange: xRange,
                    yRange: yRange
                )
                .frame(maxWidth: .infinity)
                .frame(height: isFullHeight ? UIScreen.main.bounds.height * 0.72 : 290)
                .background(Color(uiColor: .systemBackground))

                HStack(spacing: 12) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { zoomScale = min(2.0, zoomScale * 1.25) }
                    } label: {
                        Image(systemName: "arrow.left.and.right")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { zoomScale = max(0.5, zoomScale * 0.8) }
                    } label: {
                        Image(systemName: "arrow.up.and.down")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { zoomScale = 1.0 }
                    } label: {
                        Image(systemName: "viewfinder")
                            .font(.system(size: 12, weight: .semibold))
                    }
                }
                .foregroundColor(.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .fableGlassCapsule()
                .padding(12)
            }

            if !isFullHeight {
                Divider().opacity(0.25)
                VStack(spacing: 14) {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(FablePalette.blue)
                            .frame(width: 10, height: 10)
                        Text(initialTitle)
                            .font(.system(size: 17, design: .serif))
                            .foregroundColor(.primary)
                        Spacer()
                        Button {
                            withAnimation { isVisible.toggle() }
                        } label: {
                            Image(systemName: isVisible ? "eye" : "eye.slash")
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                }
                Spacer()
            }
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }
}
