//
//  GeneratedImage.swift
//  Lumi
//
//  An image Lumi created for the user (Premium). The picture itself is a file
//  in Application Support/Images; this is its description.
//

import Foundation

nonisolated enum ImageStyle: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case auto
    case photo
    case illustration
    case threeD
    case anime
    case watercolor
    case sketch

    var id: String { rawValue }
    var titleKey: String { "images.style.\(rawValue)" }

    var emoji: String {
        switch self {
        case .auto: "✨"
        case .photo: "📷"
        case .illustration: "🎨"
        case .threeD: "🧊"
        case .anime: "🌸"
        case .watercolor: "🖌️"
        case .sketch: "✏️"
        }
    }
}

nonisolated enum ImageAspect: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case square
    case portrait
    case landscape

    var id: String { rawValue }
    var titleKey: String { "images.aspect.\(rawValue)" }

    var symbol: String {
        switch self {
        case .square: "square"
        case .portrait: "rectangle.portrait"
        case .landscape: "rectangle"
        }
    }

    /// Width ÷ height.
    var ratio: CGFloat {
        switch self {
        case .square: 1
        case .portrait: 3.0 / 4.0
        case .landscape: 4.0 / 3.0
        }
    }
}

nonisolated struct GeneratedImage: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var prompt: String
    var style: ImageStyle
    var aspect: ImageAspect
    var createdAt: Date

    init(id: UUID = UUID(), prompt: String, style: ImageStyle, aspect: ImageAspect, createdAt: Date = .now) {
        self.id = id
        self.prompt = prompt
        self.style = style
        self.aspect = aspect
        self.createdAt = createdAt
    }

    var fileName: String { "\(id.uuidString).img" }
}
