import Foundation

struct MealPlan: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var date: Date
    var dishIDs: [UUID]
    var note: String = ""
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
}

