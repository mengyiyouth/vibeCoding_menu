import Foundation

struct SupabaseSyncService {
    let config: SupabaseConfig

    private var baseURL: URL {
        URL(string: config.projectURL.trimmingCharacters(in: .whitespacesAndNewlines))!
    }

    func ensureHousehold() async throws {
        let payload = [
            RemoteHousehold(
                id: config.householdID,
                name: "Eat What",
                accessToken: config.householdToken
            )
        ]

        _ = try await request(
            path: "households",
            method: "POST",
            queryItems: [URLQueryItem(name: "on_conflict", value: "id")],
            body: payload,
            prefer: "resolution=merge-duplicates,return=minimal"
        ) as EmptyResponse
    }

    func fetchSnapshot() async throws -> AppSnapshot {
        async let dishes: [RemoteDish] = request(
            path: "dishes",
            method: "GET",
            queryItems: [
                URLQueryItem(name: "household_id", value: "eq.\(config.householdID)"),
                URLQueryItem(name: "select", value: "*")
            ]
        )

        async let mealPlans: [RemoteMealPlan] = request(
            path: "meal_plans",
            method: "GET",
            queryItems: [
                URLQueryItem(name: "household_id", value: "eq.\(config.householdID)"),
                URLQueryItem(name: "select", value: "*")
            ]
        )

        async let categories: [RemoteDishCategory] = request(
            path: "dish_categories",
            method: "GET",
            queryItems: [
                URLQueryItem(name: "household_id", value: "eq.\(config.householdID)"),
                URLQueryItem(name: "select", value: "*")
            ]
        )

        return try await AppSnapshot(
            dishes: dishes.map(\.dish),
            mealPlans: mealPlans.map(\.mealPlan),
            categories: categories.map(\.category)
        )
    }

    func pushSnapshot(dishes: [Dish], mealPlans: [MealPlan], categories: [DishCategory]) async throws {
        if !categories.isEmpty {
            _ = try await request(
                path: "dish_categories",
                method: "POST",
                queryItems: [URLQueryItem(name: "on_conflict", value: "household_id,title")],
                body: categories.map { RemoteDishCategory(category: $0, householdID: config.householdID) },
                prefer: "resolution=merge-duplicates,return=minimal"
            ) as EmptyResponse
        }

        if !dishes.isEmpty {
            _ = try await request(
                path: "dishes",
                method: "POST",
                queryItems: [URLQueryItem(name: "on_conflict", value: "id")],
                body: dishes.map { RemoteDish(dish: $0, householdID: config.householdID) },
                prefer: "resolution=merge-duplicates,return=minimal"
            ) as EmptyResponse
        }

        let uniqueMealPlans = Self.uniqueMealPlans(mealPlans)

        if !uniqueMealPlans.isEmpty {
            try await deleteMealPlans(with: uniqueMealPlans.map(\.id))

            _ = try await request(
                path: "meal_plans",
                method: "POST",
                queryItems: [URLQueryItem(name: "on_conflict", value: "household_id,plan_date")],
                body: uniqueMealPlans.map { RemoteMealPlan(mealPlan: $0, householdID: config.householdID) },
                prefer: "resolution=merge-duplicates,return=minimal"
            ) as EmptyResponse
        }
    }

    func deleteMealPlan(_ mealPlan: MealPlan) async throws {
        _ = try await request(
            path: "meal_plans",
            method: "DELETE",
            queryItems: [
                URLQueryItem(name: "plan_date", value: "eq.\(Self.planDateString(for: mealPlan.date))"),
                URLQueryItem(name: "household_id", value: "eq.\(config.householdID)")
            ],
            prefer: "return=minimal"
        ) as EmptyResponse
    }

    private func deleteMealPlans(with ids: [UUID]) async throws {
        for id in ids {
            _ = try await request(
                path: "meal_plans",
                method: "DELETE",
                queryItems: [
                    URLQueryItem(name: "id", value: "eq.\(id.uuidString.lowercased())"),
                    URLQueryItem(name: "household_id", value: "eq.\(config.householdID)")
                ],
                prefer: "return=minimal"
            ) as EmptyResponse
        }
    }

    func deleteCategory(_ category: DishCategory) async throws {
        _ = try await request(
            path: "dish_categories",
            method: "DELETE",
            queryItems: [
                URLQueryItem(name: "household_id", value: "eq.\(config.householdID)"),
                URLQueryItem(name: "title", value: "eq.\(category.title)")
            ],
            prefer: "return=minimal"
        ) as EmptyResponse
    }

    private func request<Response: Decodable>(
        path: String,
        method: String,
        queryItems: [URLQueryItem] = [],
        prefer: String? = nil
    ) async throws -> Response {
        try await request(path: path, method: method, queryItems: queryItems, body: Optional<String>.none, prefer: prefer)
    }

    private func request<Body: Encodable, Response: Decodable>(
        path: String,
        method: String,
        queryItems: [URLQueryItem] = [],
        body: Body?,
        prefer: String? = nil
    ) async throws -> Response {
        var components = URLComponents(url: baseURL.appendingPathComponent("rest/v1").appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        components.queryItems = queryItems.isEmpty ? nil : queryItems

        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.setValue(config.anonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(config.anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue(config.householdToken, forHTTPHeaderField: "x-household-token")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let prefer {
            request.setValue(prefer, forHTTPHeaderField: "Prefer")
        }

        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try remoteEncoder.encode(body)
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SupabaseSyncError.invalidResponse
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "Unknown Supabase error"
            throw SupabaseSyncError.requestFailed(statusCode: httpResponse.statusCode, message: message)
        }

        if Response.self == EmptyResponse.self {
            return EmptyResponse() as! Response
        }

        return try remoteDecoder.decode(Response.self, from: data)
    }

    private var remoteEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(Self.makeTimestampFormatter().string(from: date))
        }
        return encoder
    }

    private var remoteDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)

            if let date = Self.makeTimestampFormatter().date(from: value) {
                return date
            }

            if let date = Self.makeFallbackTimestampFormatter().date(from: value) {
                return date
            }

            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(value)")
        }
        return decoder
    }

    private static func makeTimestampFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }

    private static func makeFallbackTimestampFormatter() -> ISO8601DateFormatter {
        ISO8601DateFormatter()
    }

    private static func uniqueMealPlans(_ mealPlans: [MealPlan]) -> [MealPlan] {
        var resultByDate: [Date: MealPlan] = [:]

        for mealPlan in mealPlans {
            let date = Calendar.current.startOfDay(for: mealPlan.date)
            if let existing = resultByDate[date], existing.updatedAt >= mealPlan.updatedAt {
                continue
            }
            resultByDate[date] = mealPlan
        }

        return resultByDate.values.sorted { $0.date < $1.date }
    }

    fileprivate static func planDateString(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 1970
        let month = components.month ?? 1
        let day = components.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }
}

enum SupabaseSyncError: LocalizedError {
    case invalidResponse
    case requestFailed(statusCode: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Supabase 返回了无效响应。"
        case .requestFailed(let statusCode, let message):
            return "Supabase 请求失败：\(statusCode) \(message)"
        }
    }
}

private struct EmptyResponse: Decodable {}

private struct RemoteHousehold: Codable {
    let id: String
    let name: String
    let accessToken: String

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case accessToken = "access_token"
    }
}

private struct RemoteDish: Codable {
    let id: UUID
    let householdID: String
    let name: String
    let category: DishCategory
    let notes: String
    let isFavorite: Bool
    let isArchived: Bool
    let createdAt: Date
    let updatedAt: Date

    var dish: Dish {
        Dish(
            id: id,
            name: name,
            category: category,
            notes: notes,
            isFavorite: isFavorite,
            isArchived: isArchived,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    init(dish: Dish, householdID: String) {
        self.id = dish.id
        self.householdID = householdID
        self.name = dish.name
        self.category = dish.category
        self.notes = dish.notes
        self.isFavorite = dish.isFavorite
        self.isArchived = dish.isArchived
        self.createdAt = dish.createdAt
        self.updatedAt = dish.updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case name
        case category
        case notes
        case isFavorite = "is_favorite"
        case isArchived = "is_archived"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

private struct RemoteDishCategory: Codable {
    let householdID: String
    let title: String
    let createdAt: Date
    let updatedAt: Date

    var category: DishCategory {
        DishCategory(title: title)
    }

    init(category: DishCategory, householdID: String) {
        let now = Date()
        self.householdID = householdID
        self.title = category.title
        self.createdAt = now
        self.updatedAt = now
    }

    enum CodingKeys: String, CodingKey {
        case householdID = "household_id"
        case title
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

private struct RemoteMealPlan: Codable {
    let id: UUID
    let householdID: String
    let planDate: String
    let dishIDs: [UUID]
    let note: String
    let createdAt: Date
    let updatedAt: Date

    var mealPlan: MealPlan {
        MealPlan(
            id: id,
            date: Self.localDate(from: planDate) ?? Date(),
            dishIDs: dishIDs,
            note: note,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    init(mealPlan: MealPlan, householdID: String) {
        self.id = mealPlan.id
        self.householdID = householdID
        self.planDate = SupabaseSyncService.planDateString(for: mealPlan.date)
        self.dishIDs = mealPlan.dishIDs
        self.note = mealPlan.note
        self.createdAt = mealPlan.createdAt
        self.updatedAt = mealPlan.updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case planDate = "plan_date"
        case dishIDs = "dish_ids"
        case note
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    private static func localDate(from value: String) -> Date? {
        let parts = value.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }

        var components = DateComponents()
        components.calendar = Calendar.current
        components.year = parts[0]
        components.month = parts[1]
        components.day = parts[2]
        return Calendar.current.date(from: components).map { Calendar.current.startOfDay(for: $0) }
    }
}
