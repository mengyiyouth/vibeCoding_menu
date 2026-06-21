import Foundation

struct AppSnapshot: Codable {
    var dishes: [Dish]
    var mealPlans: [MealPlan]
    var categories: [DishCategory]

    init(dishes: [Dish], mealPlans: [MealPlan], categories: [DishCategory] = DishCategory.defaults) {
        self.dishes = dishes
        self.mealPlans = mealPlans
        self.categories = categories
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.dishes = try container.decode([Dish].self, forKey: .dishes)
        self.mealPlans = try container.decode([MealPlan].self, forKey: .mealPlans)
        self.categories = try container.decodeIfPresent([DishCategory].self, forKey: .categories) ?? DishCategory.defaults
    }
}
