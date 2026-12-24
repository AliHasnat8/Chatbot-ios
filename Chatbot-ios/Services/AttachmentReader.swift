//
//  AttachmentReader.swift
//  Lumi
//
//  Turns files and photos into text, on the device. The Chatbot API only
//  takes text, so:
//  • PDFs: the text of their pages (PDFKit),
//  • text files (txt, md, csv, json, code…): their contents,
//  • photos and camera shots: the text recognised in them (Vision).
//  Nothing is uploaded here; the text is sent later, with the message, only
//  when the user taps send.
//

import Foundation
import ImageIO
import PDFKit
import UIKit
import UniformTypeIdentifiers
import Vision

nonisolated enum AttachmentReader {

    struct Result: Sendable {
        let attachment: MessageAttachment
        let text: String
    }

    enum Failure: Error, Sendable {
        /// The file could not be opened.
        case unreadable
        /// It was read, but contains no text (e.g. a photo without writing).
        case noText
        /// Not a kind of file Lumi can read.
        case unsupported
    }

    /// File types offered in the file picker.
    static let readableTypes: [UTType] = [.pdf, .plainText, .utf8PlainText, .text, .commaSeparatedText, .json, .sourceCode, .rtf]
        + [UTType(filenameExtension: "md")].compactMap { $0 }

    /// The most pages of a PDF that are read.
    private static let maxPages = 60

    // MARK: - Files

    static func read(fileAt url: URL) async throws -> Result {
        try await Task.detached(priority: .userInitiated) {
            let didAccess = url.startAccessingSecurityScopedResource()
            defer { if didAccess { url.stopAccessingSecurityScopedResource() } }

            let name = url.lastPathComponent
            let type = UTType(filenameExtension: url.pathExtension) ?? .data

            let text: String
            let kind: MessageAttachment.Kind
            if type.conforms(to: .pdf) {
                guard let document = PDFDocument(url: url) else { throw Failure.unreadable }
                let pages = min(document.pageCount, maxPages)
                text = (0..<pages).compactMap { document.page(at: $0)?.string }.joined(separator: "\n\n")
                kind = .pdf
            } else if type.conforms(to: .rtf) {
                guard let attributed = try? NSAttributedString(url: url, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) else {
                    throw Failure.unreadable
                }
                text = attributed.string
                kind = .text
            } else if type.conforms(to: .text) || type.conforms(to: .sourceCode) || url.pathExtension.lowercased() == "md" {
                guard let data = try? Data(contentsOf: url) else { throw Failure.unreadable }
                guard let decoded = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                    throw Failure.unreadable
                }
                text = decoded
                kind = .text
            } else {
                throw Failure.unsupported
            }

            let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { throw Failure.noText }
            return Result(attachment: MessageAttachment(kind: kind, name: name, characterCount: cleaned.count), text: cleaned)
        }.value
    }

    // MARK: - Photos

    /// Reads the text in a photo. `imageData` is any image format (JPEG, HEIC, PNG).
    static func read(imageData: Data, name: String) async throws -> Result {
        try await Task.detached(priority: .userInitiated) {
            guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw Failure.unreadable }

            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
            let rawOrientation = (properties?[kCGImagePropertyOrientation] as? UInt32) ?? 1
            let orientation = CGImagePropertyOrientation(rawValue: rawOrientation) ?? .up

            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = true
            let handler = VNImageRequestHandler(cgImage: image, orientation: orientation)
            try handler.perform([request])

            let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            let text = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { throw Failure.noText }

            let attachment = MessageAttachment(
                kind: .image,
                name: name,
                characterCount: text.count,
                thumbnail: thumbnail(of: source)
            )
            return Result(attachment: attachment, text: text)
        }.value
    }

    /// A small JPEG preview (about 160 px).
    private static func thumbnail(of source: CGImageSource) -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 160
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.7)
    }
}
