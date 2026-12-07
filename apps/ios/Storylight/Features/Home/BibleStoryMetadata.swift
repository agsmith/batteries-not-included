import Foundation

struct BibleStoryMetadata {
    let reference: String
    let lesson: String
}

enum BibleStoryCatalog {
    static let metadata: [String: BibleStoryMetadata] = [
        "creation-001": BibleStoryMetadata(reference: "Genesis 1", lesson: "A story of light, life, and a beautiful beginning."),
        "noah-ark-001": BibleStoryMetadata(
            reference: "Genesis 6–9",
            lesson: "A story of trust, patience, and a promise after the storm."
        ),
        "david-goliath-001": BibleStoryMetadata(reference: "1 Samuel 17", lesson: "A story of courage when a challenge feels very big."),
        "daniel-lions-001": BibleStoryMetadata(reference: "Daniel 6", lesson: "A story of peaceful trust and steadfast prayer."),
        "nativity-001": BibleStoryMetadata(reference: "Luke 2", lesson: "A story of hope, welcome, and a light for the world."),
        "good-samaritan-001": BibleStoryMetadata(reference: "Luke 10", lesson: "A story of kindness and caring for a neighbor.")
    ]

    static func forArtworkID(_ id: String) -> BibleStoryMetadata {
        metadata[id] ?? BibleStoryMetadata(
            reference: "Bible story",
            lesson: "Take a quiet moment to color and discover the story."
        )
    }
}
