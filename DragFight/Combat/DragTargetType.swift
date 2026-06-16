import Foundation

enum DragTargetType: String, CaseIterable {
    case file
    case image
    case text
    case generic

    var displayName: String {
        switch self {
        case .file: return "File"
        case .image: return "Image"
        case .text: return "Text"
        case .generic: return "Item"
        }
    }
}
