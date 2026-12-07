import Foundation

struct AustenNovelMetadata {
    let novel: String
    let scene: String
}

enum AustenNovelCatalog {
    static let metadata: [String: AustenNovelMetadata] = [
        "pride-prejudice-001": .init(novel: "Pride and Prejudice", scene: "A country house, a letter, and a little room for first impressions."),
        "sense-sensibility-001": .init(novel: "Sense and Sensibility", scene: "A quiet lakeside walk for two sisters with very different hearts."),
        "emma-001": .init(novel: "Emma", scene: "A bright village afternoon, full of flowers, friendship, and possibility."),
        "mansfield-park-001": .init(novel: "Mansfield Park", scene: "Music, manners, and a stately room waiting to be colored."),
        "persuasion-001": .init(novel: "Persuasion", scene: "A seaside promenade, remembered feelings, and a ship on the horizon."),
        "northanger-abbey-001": .init(novel: "Northanger Abbey", scene: "A grand library, an old key, and a little Gothic imagination.")
    ]

    static func forArtworkID(_ id: String) -> AustenNovelMetadata {
        metadata[id] ?? .init(novel: "An Austen novel", scene: "Take a quiet moment to color a scene from the world of Jane Austen.")
    }
}
