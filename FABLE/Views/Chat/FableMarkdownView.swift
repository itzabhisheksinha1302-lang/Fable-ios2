import SwiftUI

/// Renders AI response prose in Editorial Serif (Apple New York) or SF Pro
/// with bold lead-ins, clean bullet lists, headings, Markdown tables, and
/// inline status pill badges matching the user's screenshots.
struct FableMarkdownView: View {
    let text: String
    let fontStyle: ResponseFontStyle

    private var fontDesign: Font.Design {
        fontStyle == .serif ? .serif : .default
    }

    private enum Block {
        case line(String)
        case table(headers: [String], rows: [[String]])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .line(let rawLine):
                    renderLine(rawLine)
                case .table(let headers, let rows):
                    renderTable(headers: headers, rows: rows)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var blocks: [Block] {
        let rawLines = text.components(separatedBy: .newlines)
        var result: [Block] = []
        var idx = 0

        while idx < rawLines.count {
            let trimmed = rawLines[idx].trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("|") && trimmed.contains("|"),
               idx + 1 < rawLines.count,
               isTableSeparator(rawLines[idx + 1]) {
                let headers = parseTableRow(trimmed)
                idx += 2
                var rows: [[String]] = []
                while idx < rawLines.count {
                    let rowLine = rawLines[idx].trimmingCharacters(in: .whitespaces)
                    if rowLine.hasPrefix("|") {
                        rows.append(parseTableRow(rowLine))
                        idx += 1
                    } else {
                        break
                    }
                }
                result.append(.table(headers: headers, rows: rows))
            } else {
                result.append(.line(rawLines[idx]))
                idx += 1
            }
        }
        return result
    }

    private func isTableSeparator(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("|") else { return false }
        let stripped = trimmed
            .replacingOccurrences(of: "|", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: ":", with: "")
            .trimmingCharacters(in: .whitespaces)
        return stripped.isEmpty
    }

    private func parseTableRow(_ line: String) -> [String] {
        var trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("|") { trimmed.removeFirst() }
        if trimmed.hasSuffix("|") { trimmed.removeLast() }
        return trimmed.split(separator: "|", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }

    @ViewBuilder
    private func renderTable(headers: [String], rows: [[String]]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(Array(headers.enumerated()), id: \.offset) { _, header in
                    Text(header)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.vertical, 10)

            Divider().opacity(0.45)

            ForEach(Array(rows.enumerated()), id: \.offset) { rowIdx, row in
                HStack(alignment: .top, spacing: 12) {
                    ForEach(0..<headers.count, id: \.self) { colIdx in
                        let cell = colIdx < row.count ? row[colIdx] : ""
                        renderTableCell(cell)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.vertical, 10)

                if rowIdx < rows.count - 1 {
                    Divider().opacity(0.28)
                }
            }
        }
        .padding(.vertical, 4)
    }


    @ViewBuilder
    private func renderTableCell(_ cell: String) -> some View {
        if cell.contains("[STATUS:") {
            let parts = extractStatusPills(from: cell)
            HStack(spacing: 6) {
                ForEach(Array(parts.pills.enumerated()), id: \.offset) { _, pill in
                    statusPillView(label: pill.label, colorName: pill.color)
                }
                if !parts.textOnly.isEmpty {
                    Text(parts.textOnly)
                        .font(.system(size: 13.5, design: fontDesign))
                        .foregroundColor(.primary)
                }
            }
        } else {
            Text(cell)
                .font(.system(size: 13.5, design: fontDesign))
                .foregroundColor(.primary)
        }
    }

    @ViewBuilder
    private func renderLine(_ rawLine: String) -> some View {
        let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            Spacer().frame(height: 2)
        } else if trimmed.hasPrefix("### ") {
            inlineRichText(String(trimmed.dropFirst(4)), size: 16.5, weight: .semibold)
                .padding(.top, 4)
        } else if trimmed.hasPrefix("## ") {
            inlineRichText(String(trimmed.dropFirst(3)), size: 18, weight: .bold)
                .padding(.top, 6)
        } else if trimmed.hasPrefix("# ") {
            inlineRichText(String(trimmed.dropFirst(2)), size: 20, weight: .bold)
                .padding(.top, 6)
        } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("•")
                    .font(.system(size: 16, weight: .bold, design: fontDesign))
                    .foregroundColor(.primary)
                renderLineWithStatusPills(String(trimmed.dropFirst(2)))
            }
            .padding(.leading, 6)
        } else {
            renderLineWithStatusPills(trimmed)
        }
    }

    @ViewBuilder
    private func renderLineWithStatusPills(_ line: String) -> some View {
        if line.contains("[STATUS:") {
            let parts = extractStatusPills(from: line)
            if parts.textOnly.isEmpty && !parts.pills.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(parts.pills.enumerated()), id: \.offset) { _, pill in
                            statusPillView(label: pill.label, colorName: pill.color)
                        }
                    }
                }
            } else {
                HStack(spacing: 6) {
                    if !parts.textOnly.isEmpty {
                        inlineRichText(parts.textOnly, size: 16, weight: .regular)
                    }
                    ForEach(Array(parts.pills.enumerated()), id: \.offset) { _, pill in
                        statusPillView(label: pill.label, colorName: pill.color)
                    }
                }
            }
        } else {
            inlineRichText(line, size: 16, weight: .regular)
        }
    }

    private func extractStatusPills(from line: String) -> (textOnly: String, pills: [(label: String, color: String)]) {
        var remaining = line
        var pills: [(String, String)] = []
        while let range = remaining.range(of: #"\[STATUS:([^|\]]+)\|([^\]]+)\]"#, options: .regularExpression) {
            let tag = String(remaining[range])
            let inner = tag.dropFirst(8).dropLast(1).split(separator: "|", maxSplits: 1)
            let label = inner.first.map(String.init) ?? "Status"
            let color = inner.count > 1 ? String(inner[1]).lowercased() : "green"
            pills.append((label, color))
            remaining.removeSubrange(range)
        }
        return (remaining.trimmingCharacters(in: .whitespaces), pills)
    }

    private func statusPillView(label: String, colorName: String) -> some View {
        let color = statusColor(colorName)
        return Text(label)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.15), in: Capsule())
    }

    private func inlineRichText(_ content: String, size: CGFloat, weight: Font.Weight) -> some View {
        let attributed = (try? AttributedString(
            markdown: content,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(content)

        return Text(attributed)
            .font(.system(size: size, weight: weight, design: fontDesign))
            .foregroundColor(.primary)
            .lineSpacing(4.5)
    }

    private func statusColor(_ name: String) -> Color {
        switch name {
        case "green", "success": return .green
        case "red", "error", "failed": return .red
        case "orange", "warning": return .orange
        default: return FablePalette.blue
        }
    }
}
