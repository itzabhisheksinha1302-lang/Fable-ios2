import SwiftUI
import UIKit

/// Renders AI response prose in Editorial Serif or SF Pro with bold lead-ins,
/// bullet lists, headings, fenced code blocks, dividers, Markdown tables,
/// and inline status pills (supporting both `[STATUS:Label|color]` and `[STATUS:Label]`).
struct FableMarkdownView: View {
    let text: String
    let fontStyle: ResponseFontStyle

    private var fontDesign: Font.Design {
        fontStyle == .serif ? .serif : .default
    }

    private static let resolvedSerifFontName: String? = {
        for family in UIFont.familyNames {
            if family.localizedCaseInsensitiveContains("Anthropic") && family.localizedCaseInsensitiveContains("Serif") {
                if let first = UIFont.fontNames(forFamilyName: family).first {
                    return first
                }
            }
        }
        let candidates = ["AnthropicSerifWebText-Regular", "AnthropicSerifWebText", "Anthropic Serif Web Text"]
        for name in candidates where UIFont(name: name, size: 15) != nil {
            return name
        }
        return nil
    }()

    private func responseFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if fontStyle == .serif, let customName = Self.resolvedSerifFontName {
            return Font.custom(customName, size: size).weight(weight)
        }
        return responseFont(size: size, weight: weight)
    }


    private enum Block {
        case line(String)
        case divider
        case codeBlock(String)
        case table(headers: [String], rows: [[String]])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .line(let rawLine):
                    renderLine(rawLine)
                case .divider:
                    Divider().opacity(0.30).padding(.vertical, 4)
                case .codeBlock(let code):
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text("Code")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.secondary)
                            Spacer()
                            Button {
                                UIPasteboard.general.string = code
                            } label: {
                                Label("Copy", systemImage: "doc.on.doc")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                        .padding(.bottom, 4)

                        Divider().opacity(0.25)

                        ScrollView(.horizontal, showsIndicators: false) {
                            Text(code)
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundColor(.primary)
                                .padding(12)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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

            if trimmed.hasPrefix("```") {
                idx += 1
                var codeLines: [String] = []
                while idx < rawLines.count {
                    let cur = rawLines[idx]
                    if cur.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                        idx += 1
                        break
                    }
                    codeLines.append(cur)
                    idx += 1
                }
                result.append(.codeBlock(codeLines.joined(separator: "\n")))
            } else if trimmed == "---" || trimmed == "***" {
                result.append(.divider)
                idx += 1
            } else if trimmed.hasPrefix("|") && trimmed.contains("|"),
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
        let needsScroll = headers.count > 2
        let colWidth: CGFloat = needsScroll ? 135 : 0

        let tableContent = VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(Array(headers.enumerated()), id: \.offset) { _, header in
                    inlineRichText(header, size: 13.5, weight: .semibold)
                        .frame(width: needsScroll ? colWidth : nil, alignment: .leading)
                        .frame(maxWidth: needsScroll ? nil : .infinity, alignment: .leading)
                }
            }
            .padding(.vertical, 10)

            Divider().opacity(0.45)

            ForEach(Array(rows.enumerated()), id: \.offset) { rowIdx, row in
                HStack(alignment: .top, spacing: 12) {
                    ForEach(0..<headers.count, id: \.self) { colIdx in
                        let cell = colIdx < row.count ? row[colIdx] : ""
                        renderTableCell(cell)
                            .frame(width: needsScroll ? colWidth : nil, alignment: .leading)
                            .frame(maxWidth: needsScroll ? nil : .infinity, alignment: .leading)
                    }
                }
                .padding(.vertical, 10)

                if rowIdx < rows.count - 1 {
                    Divider().opacity(0.28)
                }
            }
        }

        if needsScroll {
            ScrollView(.horizontal, showsIndicators: false) {
                tableContent
            }
            .padding(.vertical, 4)
        } else {
            tableContent.padding(.vertical, 4)
        }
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
                    inlineRichText(parts.textOnly, size: 13.5, weight: .regular)
                }
            }
        } else {
            inlineRichText(cell, size: 13.5, weight: .regular)
        }
    }

    @ViewBuilder
    private func renderLine(_ rawLine: String) -> some View {
        let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            Spacer().frame(height: 2)
        } else if trimmed.hasPrefix("### ") {
            inlineRichText(String(trimmed.dropFirst(4)), size: 18, weight: .semibold)
                .padding(.top, 4)
        } else if trimmed.hasPrefix("## ") {
            inlineRichText(String(trimmed.dropFirst(3)), size: 21, weight: .bold)
                .padding(.top, 6)
        } else if trimmed.hasPrefix("# ") {
            inlineRichText(String(trimmed.dropFirst(2)), size: 25, weight: .bold)
                .padding(.top, 6)
        } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("•")
                    .font(responseFont(size: 16, weight: .bold))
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
                        inlineRichText(parts.textOnly, size: 15.5, weight: .regular)
                    }
                    ForEach(Array(parts.pills.enumerated()), id: \.offset) { _, pill in
                        statusPillView(label: pill.label, colorName: pill.color)
                    }
                }
            }
        } else {
            inlineRichText(line, size: 15.5, weight: .regular)
        }
    }

    private func extractStatusPills(from line: String) -> (textOnly: String, pills: [(label: String, color: String)]) {
        var remaining = line
        var pills: [(String, String)] = []
        while let range = remaining.range(of: #"\[STATUS:([^\]]+)\]"#, options: .regularExpression) {
            let tag = String(remaining[range])
            let inner = tag.dropFirst(8).dropLast(1).split(separator: "|", maxSplits: 1)
            let label = inner.first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? "Status"
            let color = inner.count > 1 ? String(inner[1]).trimmingCharacters(in: .whitespaces).lowercased() : inferStatusColor(from: label)
            pills.append((label, color))
            remaining.removeSubrange(range)
        }
        return (remaining.trimmingCharacters(in: .whitespaces), pills)
    }

    private func inferStatusColor(from label: String) -> String {
        let lower = label.lowercased()
        if lower.contains("support") && !lower.contains("not") || lower.contains("success") || lower.contains("active") || lower.contains("released") {
            return "green"
        }
        if lower.contains("not support") || lower.contains("fail") || lower.contains("error") {
            return "red"
        }
        if lower.contains("proto") || lower.contains("test") || lower.contains("concept") || lower.contains("pending") {
            return "orange"
        }
        return "blue"
    }

    private func statusPillView(label: String, colorName: String) -> some View {
        let color = statusColor(colorName)
        return Text(label)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundColor(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.15), in: Capsule())
    }


    private func cleanMath(_ raw: String) -> String {
        var s = raw
        // Strip $$...$$ and $...$ math delimiters
        s = s.replacingOccurrences(of: "$$", with: "")
        while let r = s.range(of: #"\$([^$]+)\$"#, options: .regularExpression) {
            let inner = String(s[r]).dropFirst().dropLast()
            s.replaceSubrange(r, with: inner)
        }
        let replacements: [(String, String)] = [
            ("\\times", "×"), ("\\div", "÷"), ("\\cdot", "·"),
            ("\\leq", "≤"), ("\\geq", "≥"), ("\\neq", "≠"),
            ("\\approx", "≈"), ("\\pm", "±"), ("\\pi", "π"),
            ("\\rightarrow", "→"), ("\\leftarrow", "←"),
            ("^2", "²"), ("^3", "³")
        ]
        for (old, new) in replacements {
            s = s.replacingOccurrences(of: old, with: new)
        }
        return s
    }

    private func inlineRichText(_ content: String, size: CGFloat, weight: Font.Weight) -> some View {
        let cleaned = cleanMath(content)
        let attributed = (try? AttributedString(
            markdown: cleaned,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(cleaned)

        return Text(attributed)
            .font(responseFont(size: size, weight: weight))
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
