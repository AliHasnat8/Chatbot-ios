//
//  ImageStore.swift
//  Lumi
//
//  The user's created images, on the device: files in
//  `Application Support/Images`, their descriptions in `images.json`.
//

import Foundation
import Observation
import OSLog
import SwiftUI
import UIKit

@Observable
final class ImageStore {

    /// Newest first.
    private(set) var images: [GeneratedImage] = []
    private(set) var isLoaded = false

    @ObservationIgnored private let folder = FileStorage.directory("Images")
    @ObservationIgnored private var cache: [UUID: UIImage] = [:]

    private var indexURL: URL { folder.appendingPathComponent("images.json") }

    func load() async {
        guard !isLoaded else { return }
        let url = indexURL
        let loaded = await Task.detached(priority: .userInitiated) { () -> [GeneratedImage] in
            guard let data = try? Data(contentsOf: url) else { return [] }
            return (try? FileStorage.makeDecoder().decode([GeneratedImage].self, from: data)) ?? []
        }.value
        images = loaded.sorted { $0.createdAt > $1.createdAt }
        isLoaded = true
    }

    func image(id: UUID) -> GeneratedImage? { images.first { $0.id == id } }

    /// The picture, from memory or disk.
    func picture(for id: UUID) -> UIImage? {
        if let cached = cache[id] { return cached }
        guard let meta = image(id: id),
              let data = try? Data(contentsOf: folder.appendingPathComponent(meta.fileName)),
              let picture = UIImage(data: data) else { return nil }
        cache[id] = picture
        return picture
    }

    /// Saves a new picture and its description.
    func add(_ meta: GeneratedImage, data: Data) {
        FileStorage.write(data, to: folder.appendingPathComponent(meta.fileName))
        if let picture = UIImage(data: data) { cache[meta.id] = picture }
        withAnimation(AppAnimation.bouncy) { images.insert(meta, at: 0) }
        persist()
    }

    func delete(_ id: UUID) {
        guard let meta = image(id: id) else { return }
        withAnimation(AppAnimation.standard) { images.removeAll { $0.id == id } }
        cache[id] = nil
        FileStorage.remove(folder.appendingPathComponent(meta.fileName))
        persist()
    }

    private func persist() {
        do {
            FileStorage.write(try FileStorage.makeEncoder().encode(images), to: indexURL)
        } catch {
            AppLog.storage.error("Encode images failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
