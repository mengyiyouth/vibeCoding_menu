import Foundation

struct DishCategory: Codable, Equatable, Hashable, Identifiable {
    var title: String

    var id: String { title }

    init(title: String) {
        self.title = title
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        self.title = Self.title(forStoredValue: value)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(title)
    }

    var symbolName: String {
        switch title {
        case "主食": return "takeoutbag.and.cup.and.straw.fill"
        case "荤菜": return "flame.fill"
        case "素菜": return "leaf.fill"
        case "汤": return "cup.and.saucer.fill"
        case "凉菜": return "snowflake"
        case "甜品": return "birthday.cake.fill"
        case "早餐": return "sunrise.fill"
        case "夜宵": return "moon.stars.fill"
        default: return "square.grid.2x2.fill"
        }
    }

    static let staple = DishCategory(title: "主食")
    static let meat = DishCategory(title: "荤菜")
    static let vegetable = DishCategory(title: "素菜")
    static let soup = DishCategory(title: "汤")
    static let coldDish = DishCategory(title: "凉菜")
    static let dessert = DishCategory(title: "甜品")
    static let other = DishCategory(title: "其他")

    static let defaults: [DishCategory] = [
        .staple,
        .meat,
        .vegetable,
        .soup,
        .coldDish,
        .dessert,
        .other
    ]

    static func normalized(_ title: String) -> DishCategory? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return DishCategory(title: trimmed)
    }

    private static func title(forStoredValue value: String) -> String {
        switch value {
        case "staple": return "主食"
        case "meat": return "荤菜"
        case "vegetable": return "素菜"
        case "soup": return "汤"
        case "coldDish": return "凉菜"
        case "dessert": return "甜品"
        case "other": return "其他"
        default: return value
        }
    }
}
