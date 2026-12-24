//
//  ConversationStore.swift
//  Lumi
//
//  All conversations, one JSON file each in `Application Support/Conversations`.
//  Only the conversation that changed is rewritten.
//

import Foundation
import Observation
import SwiftUI
import OSLog

@Observable
final class ConversationStore {

    /// Newest activity first, pinned ones included (the sidebar groups them).
    private(set) var conversations: [Conversation] = []
    private(set) var isLoaded = false

    @ObservationIgnored private let folder = FileStorage.directory("Conversations")

    // MARK: - Loading

    func load() async {
        guard !isLoaded else { return }
        let folder = folder
        let loaded = await Task.detached(priority: .userInitiated) { () -> [Conversation] in
            let decoder = FileStorage.makeDecoder()
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            return files
                .filter { $0.pathExtension == "json" }
                .compactMap { url in
                    guard let data = try? Data(contentsOf: url) else { return nil }
                    return try? decoder.decode(Conversation.self, from: data)
                }
        }.value
        conversations = loaded
            .filter { !$0.messages.isEmpty }
            .sorted { $0.updatedAt > $1.updatedAt }
        isLoaded = true
        AppLog.storage.info("Loaded \(self.conversations.count) conversations")
    }

    // MARK: - Reading

    func conversation(id: UUID?) -> Conversation? {
        guard let id else { return nil }
        return conversations.first { $0.id == id }
    }

    /// Conversations whose title or messages contain `query`.
    func search(_ query: String) -> [Conversation] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return conversations }
        return conversations.filter { conversation in
            conversation.title.localizedCaseInsensitiveContains(trimmed)
                || conversation.messages.contains { $0.text.localizedCaseInsensitiveContains(trimmed) }
        }
    }

    // MARK: - Writing

    /// Inserts or replaces a conversation and saves it.
    func upsert(_ conversation: Conversation) {
        var updated = conversation
        updated.updatedAt = .now
        withAnimation(AppAnimation.standard) {
            if let index = conversations.firstIndex(where: { $0.id == updated.id }) {
                conversations[index] = updated
                if index != 0 {
                    conversations.remove(at: index)
                    conversations.insert(updated, at: 0)
                }
            } else {
                conversations.insert(updated, at: 0)
            }
        }
        save(updated)
    }

    /// Changes a conversation in place. Does not move it to the top unless `touch` is true.
    func update(_ id: UUID, touch: Bool = true, _ change: (inout Conversation) -> Void) {
        guard var conversation = conversations.first(where: { $0.id == id }) else { return }
        change(&conversation)
        if touch {
            upsert(conversation)
        } else if let index = conversations.firstIndex(where: { $0.id == id }) {
            conversations[index] = conversation
            save(conversation)
        }
    }

    func rename(_ id: UUID, to title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        update(id, touch: false) {
            $0.title = trimmed
            $0.hasCustomTitle = true
        }
    }

    func togglePin(_ id: UUID) {
        withAnimation(AppAnimation.snappy) {
            update(id, touch: false) { $0.isPinned.toggle() }
        }
    }

    func delete(_ id: UUID) {
        withAnimation(AppAnimation.standard) {
            conversations.removeAll { $0.id == id }
        }
        FileStorage.remove(fileURL(for: id))
    }

    func deleteAll() {
        let ids = conversations.map(\.id)
        withAnimation(AppAnimation.standard) { conversations.removeAll() }
        ids.forEach { FileStorage.remove(fileURL(for: $0)) }
    }

    // MARK: - Files

    private func fileURL(for id: UUID) -> URL {
        folder.appendingPathComponent("\(id.uuidString).json")
    }

    private func save(_ conversation: Conversation) {
        guard !conversation.messages.isEmpty else { return }
        do {
            let data = try FileStorage.makeEncoder().encode(conversation)
            FileStorage.write(data, to: fileURL(for: conversation.id))
        } catch {
            AppLog.storage.error("Encode failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
