//
//  FileStorage.swift
//  Lumi
//
//  Where on-device data lives, and an ordered background writer.
//
//  Files go in Application Support (backed up, never shown in Files), with
//  complete-until-first-unlock protection. Writes run on one serial queue so
//  two saves of the same file can never land out of order.
//

import Foundation
import OSLog

nonisolated enum FileStorage {

    private static let queue = DispatchQueue(label: "sg.chatbot.ios.storage", qos: .utility)

    /// `Application Support/<folder>`, created on first use.
    static func directory(_ folder: String) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent(folder, isDirectory: true)
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }

    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }

    /// Writes `data` atomically on the storage queue.
    static func write(_ data: Data, to url: URL) {
        queue.async {
            do {
                try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            } catch {
                Logger(subsystem: "sg.chatbot.ios", category: "Storage")
                    .error("Write failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Deletes a file on the storage queue (after any pending write to it).
    static func remove(_ url: URL) {
        queue.async {
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// Waits for every queued write to finish.
    static func flush() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async { continuation.resume() }
        }
    }
}
