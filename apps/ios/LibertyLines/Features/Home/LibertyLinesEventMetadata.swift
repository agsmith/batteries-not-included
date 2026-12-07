import Foundation

struct LibertyLinesEvent {
    let era: String
    let reference: String
}

enum LibertyLinesEventCatalog {
    static func forArtworkID(_ id: String) -> LibertyLinesEvent {
        switch id {
        case "declaration-001": return LibertyLinesEvent(era: "1776", reference: "Declaration of Independence")
        case "boston-tea-party-001": return LibertyLinesEvent(era: "1773", reference: "Boston Harbor")
        case "oregon-trail-001": return LibertyLinesEvent(era: "1840s", reference: "Oregon Trail")
        case "transcontinental-railroad-001": return LibertyLinesEvent(era: "1869", reference: "Promontory Summit")
        case "statue-liberty-001": return LibertyLinesEvent(era: "1885", reference: "New York Harbor")
        case "apollo-11-001": return LibertyLinesEvent(era: "1969", reference: "Apollo 11")
        default: return LibertyLinesEvent(era: "United States history", reference: "A moment from the American story")
        }
    }
}
