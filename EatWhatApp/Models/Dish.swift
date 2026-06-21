import Foundation

struct Dish: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var category: DishCategory
    var notes: String = ""
    var isFavorite: Bool = false
    var isArchived: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
}

