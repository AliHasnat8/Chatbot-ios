//
//  MarkdownText.swift
//  Lumi
//
//  Renders Lumi's Markdown: headings, paragraphs, bullet and numbered lists,
//  quotes, dividers, tables and code blocks (with a copy button), with inline
//  bold, italics, code and links. Text is selectable.
//

import Localize_Swift
import SwiftUI
import UIKit

struct MarkdownText: View {

    let markdown: String
    var font: Font = AppFont.chat

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs + 2) {
            ForEach(Array(MarkdownParser.blocks(from: markdown).enumerated()), id: \.offset) { _, block in
                view(for: block)
            }
        }
        .tint(AppColor.brand)
    }

    @ViewBuilder
    private func view(for block: MarkdownBlock) -> some View {
        switch block {
        case let .paragraph(text):
            inlineText(text)

        case let .heading(level, text):
            Text(MarkdownParser.inline(text))
                .font(level <= 2 ? AppFont.title2 : AppFont.headline)
                .foregroundStyle(AppColor.textPrimary)
                .padding(.top, level <= 2 ? 4 : 0)

        case let .bullet(text, indent):
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.xs) {
                Circle()
                    .fill(indent == 0 ? AppColor.brand : AppColor.textTertiary)
                    .frame(width: Responsive.size(6), height: Responsive.size(6))
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
                inlineText(text)
            }
            .padding(.leading, CGFloat(indent) * 16)

        case let .numbered(number, text, indent):
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.xs) {
                Text(number)
                    .font(font.weight(.semibold))
                    .foregroundStyle(AppColor.brand)
                    .monospacedDigit()
                inlineText(text)
            }
            .padding(.leading, CGFloat(indent) * 16)

        case let .quote(text):
            HStack(spacing: AppSpacing.sm) {
                Capsule().fill(AppColor.brand.opacity(0.5)).frame(width: Responsive.size(3))
                inlineText(text).foregroundStyle(AppColor.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)

        case .divider:
            Rectangle().fill(AppColor.separator).frame(height: 1).padding(.vertical, 4)

        case let .code(language, code):
            CodeBlockView(language: language, code: code)

        case let .table(rows):
            MarkdownTableView(rows: rows)
        }
    }

    private func inlineText(_ text: String) -> some View {
        Text(MarkdownParser.inline(text))
            .font(font)
            .foregroundStyle(AppColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Code block

struct CodeBlockView: View {

    let language: String?
    let code: String

    @Environment(\.haptics) private var haptics
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text((language?.isEmpty == false ? language! : "markdown.code".localized()).lowercased())
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textSecondary)
                Spacer()
                Button {
                    UIPasteboard.general.string = code
                    haptics.play(.success)
                    withAnimation(AppAnimation.snappy) { copied = true }
                    Task {
                        try? await Task.sleep(for: .seconds(1.6))
                        withAnimation(AppAnimation.snappy) { copied = false }
                    }
                } label: {
                    Label(copied ? "common.copied".localized() : "common.copy".localized(),
                          systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(AppFont.caption)
                        .foregroundStyle(copied ? AppColor.success : AppColor.textSecondary)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, AppSpacing.sm)
            .padding(.vertical, AppSpacing.xs)

            Rectangle().fill(AppColor.separator).frame(height: 0.5)

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(AppFont.code)
                    .foregroundStyle(AppColor.textPrimary)
                    .textSelection(.enabled)
                    .padding(AppSpacing.sm)
            }
        }
        .background(AppColor.codeBackground, in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous).strokeBorder(AppColor.separator, lineWidth: 0.5))
    }
}

// MARK: - Table

struct MarkdownTableView: View {

    let rows: [[String]]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            Text(MarkdownParser.inline(cell))
                                .font(index == 0 ? AppFont.footnote.weight(.semibold) : AppFont.footnote)
                                .foregroundStyle(index == 0 ? AppColor.textSecondary : AppColor.textPrimary)
                                .padding(.horizontal, AppSpacing.sm)
                                .padding(.vertical, AppSpacing.xs)
                                .frame(minWidth: 80, alignment: .leading)
                        }
                    }
                    if index < rows.count - 1 {
                        Rectangle().fill(AppColor.separator).frame(height: 0.5).gridCellUnsizedAxes(.horizontal)
                    }
                }
            }
            .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous).strokeBorder(AppColor.separator, lineWidth: 0.5))
        }
    }
}

// MARK: - Parser

nonisolated enum MarkdownBlock: Hashable, Sendable {
    case paragraph(String)
    case heading(level: Int, text: String)
    case bullet(text: String, indent: Int)
    case numbered(number: String, text: String, indent: Int)
    case quote(String)
    case divider
    case code(language: String?, code: String)
    case table(rows: [[String]])
}

nonisolated enum MarkdownParser {

    static func blocks(from markdown: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var table: [[String]] = []
        var inCode = false
        var codeLanguage: String?
        var codeLines: [String] = []

        func flushParagraph() {
            if !paragraph.isEmpty {
                blocks.append(.paragraph(paragraph.joined(separator: "\n")))
                paragraph.removeAll()
            }
        }
        func flushTable() {
            if !table.isEmpty {
                blocks.append(.table(rows: table))
                table.removeAll()
            }
        }

        for rawLine in markdown.components(separatedBy: "\n") {
            let line = rawLine.replacingOccurrences(of: "\t", with: "    ")
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if inCode {
                if trimmed.hasPrefix("```") {
                    blocks.append(.code(language: codeLanguage, code: codeLines.joined(separator: "\n")))
                    inCode = false
                    codeLines.removeAll()
                } else {
                    codeLines.append(line)
                }
                continue
            }

            if trimmed.hasPrefix("```") {
                flushParagraph(); flushTable()
                inCode = true
                let language = trimmed.dropFirst(3).trimmingCharacters(in: .whitespaces)
                codeLanguage = language.isEmpty ? nil : language
                continue
            }

            if trimmed.hasPrefix("|") {
                flushParagraph()
                let isSeparator = trimmed.allSatisfy { "|-: ".contains($0) }
                if !isSeparator {
                    let cells = trimmed
                        .trimmingCharacters(in: CharacterSet(charactersIn: "|"))
                        .components(separatedBy: "|")
                        .map { $0.trimmingCharacters(in: .whitespaces) }
                    table.append(cells)
                }
                continue
            }
            flushTable()

            if trimmed.isEmpty {
                flushParagraph()
                continue
            }

            let indent = (line.prefix { $0 == " " }.count) / 2

            if let heading = headingLevel(of: trimmed) {
                flushParagraph()
                blocks.append(.heading(level: heading, text: String(trimmed.dropFirst(heading + 1))))
            } else if ["---", "***", "___"].contains(trimmed) {
                flushParagraph()
                blocks.append(.divider)
            } else if trimmed.hasPrefix(">") {
                flushParagraph()
                blocks.append(.quote(trimmed.dropFirst().trimmingCharacters(in: .whitespaces)))
            } else if let bullet = bulletText(of: trimmed) {
                flushParagraph()
                blocks.append(.bullet(text: bullet, indent: min(indent, 3)))
            } else if let (number, text) = numbered(trimmed) {
                flushParagraph()
                blocks.append(.numbered(number: number, text: text, indent: min(indent, 3)))
            } else {
                paragraph.append(trimmed)
            }
        }

        if inCode {
            blocks.append(.code(language: codeLanguage, code: codeLines.joined(separator: "\n")))
        }
        flushTable()
        flushParagraph()
        return blocks
    }

    private static func headingLevel(of line: String) -> Int? {
        let hashes = line.prefix { $0 == "#" }.count
        guard (1...6).contains(hashes), line.dropFirst(hashes).first == " " else { return nil }
        return hashes
    }

    private static func bulletText(of line: String) -> String? {
        for marker in ["- ", "* ", "+ ", "• "] where line.hasPrefix(marker) {
            return String(line.dropFirst(marker.count))
        }
        return nil
    }

    private static func numbered(_ line: String) -> (String, String)? {
        let digits = line.prefix { $0.isNumber }
        guard !digits.isEmpty, digits.count <= 3 else { return nil }
        let rest = line.dropFirst(digits.count)
        guard let marker = rest.first, marker == "." || marker == ")", rest.dropFirst().first == " " else { return nil }
        return ("\(digits).", String(rest.dropFirst(2)))
    }

    /// Inline Markdown (bold, italics, code, links) as an attributed string.
    @MainActor static func inline(_ text: String) -> AttributedString {
        var options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        options.failurePolicy = .returnPartiallyParsedIfPossible
        guard var attributed = try? AttributedString(markdown: text, options: options) else {
            return AttributedString(text)
        }
        let codeRanges = attributed.runs
            .filter { $0.inlinePresentationIntent?.contains(.code) == true }
            .map(\.range)
        for range in codeRanges {
            attributed[range].font = AppFont.code
            attributed[range].backgroundColor = AppColor.codeBackground
        }
        return attributed
    }
}
