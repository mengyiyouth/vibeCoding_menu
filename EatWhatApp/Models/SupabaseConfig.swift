import Foundation

struct SupabaseConfig: Codable, Equatable {
    var projectURL: String
    var anonKey: String
    var householdID: String
    var householdToken: String

    var isConfigured: Bool {
        URL(string: projectURL) != nil
            && !anonKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && UUID(uuidString: householdID) != nil
            && !householdToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static let empty = SupabaseConfig(projectURL: "", anonKey: "", householdID: "", householdToken: "")

    static func load() -> SupabaseConfig {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let config = try? JSONDecoder().decode(SupabaseConfig.self, from: data) else {
            return .empty
        }

        return config
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.storageKey)
    }

    static func newHouseholdID() -> String {
        UUID().uuidString.lowercased()
    }

    static func newHouseholdToken() -> String {
        UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    }

    private static let storageKey = "eatWhat.supabaseConfig"
}

