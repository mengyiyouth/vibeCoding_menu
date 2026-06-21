import Foundation
import SwiftUI

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var dishes: [Dish]
    @Published private(set) var mealPlans: [MealPlan]
    @Published private(set) var categories: [DishCategory]
    @Published private(set) var supabaseConfig: SupabaseConfig
    @Published private(set) var syncMessage: String

    private let calendar: Calendar
    private let storageURL: URL
    private let supabasePushDebounceNanoseconds: UInt64 = 1_000_000_000
    private let supabasePollingIntervalNanoseconds: UInt64 = 30_000_000_000
    private var autoSyncTask: Task<Void, Never>?
    private var pendingPushTask: Task<Void, Never>?
    private var isSupabaseRequestInFlight = false
    private var needsSupabasePushAfterInFlight = false
    private var pendingDeletedMealPlanDates: Set<Date> = []
    private var pendingDeletedCategoryTitles: Set<String> = []

    static var live: AppStore {
        AppStore()
    }

    static var preview: AppStore {
        AppStore(useSampleData: true)
    }

    init(calendar: Calendar = .current, useSampleData: Bool = false) {
        self.calendar = calendar

        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folderURL = baseURL.appendingPathComponent("EatWhat", isDirectory: true)
        self.storageURL = folderURL.appendingPathComponent("snapshot.json")
        let savedSupabaseConfig = SupabaseConfig.load()
        self.supabaseConfig = savedSupabaseConfig
        self.syncMessage = savedSupabaseConfig.isConfigured ? "Supabase 已配置" : "Supabase 未配置"

        if useSampleData {
            let snapshot = AppStore.sampleSnapshot()
            self.dishes = snapshot.dishes
            self.mealPlans = Self.uniqueMealPlans(snapshot.mealPlans, calendar: calendar)
            self.categories = snapshot.categories
            return
        }

        do {
            let snapshot = try Self.loadSnapshot(from: storageURL)
            self.dishes = snapshot.dishes
            self.mealPlans = Self.uniqueMealPlans(snapshot.mealPlans, calendar: calendar)
            self.categories = Self.mergedCategories(snapshot.categories, dishes: snapshot.dishes)
        } catch {
            let snapshot = Self.sampleSnapshot()
            self.dishes = snapshot.dishes
            self.mealPlans = Self.uniqueMealPlans(snapshot.mealPlans, calendar: calendar)
            self.categories = snapshot.categories
            persist()
        }
    }

    var activeDishes: [Dish] {
        dishes.filter { !$0.isArchived }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var favoriteDishes: [Dish] {
        activeDishes.filter { $0.isFavorite }
    }

    var sortedMealPlans: [MealPlan] {
        mealPlans.sorted { $0.date < $1.date }
    }

    var allCategories: [DishCategory] {
        Self.mergedCategories(categories, dishes: dishes)
    }

    func dish(with id: UUID) -> Dish? {
        dishes.first { $0.id == id }
    }

    func mealPlan(for date: Date) -> MealPlan? {
        let target = calendar.startOfDayNormalized(for: date)
        return mealPlans.first { calendar.startOfDayNormalized(for: $0.date) == target }
    }

    func dishes(in mealPlan: MealPlan) -> [Dish] {
        mealPlan.dishIDs.compactMap { dish(with: $0) }.filter { !$0.isArchived }
    }

    func addDish(name: String, category: DishCategory, notes: String, isFavorite: Bool) {
        let now = Date()
        let dish = Dish(name: name, category: category, notes: notes, isFavorite: isFavorite, isArchived: false, createdAt: now, updatedAt: now)
        ensureCategory(category)
        dishes.append(dish)
        persist()
        scheduleSupabasePush()
    }

    func updateDish(_ dish: Dish) {
        guard let index = dishes.firstIndex(where: { $0.id == dish.id }) else { return }
        var updated = dish
        updated.updatedAt = Date()
        ensureCategory(updated.category)
        dishes[index] = updated
        persist()
        scheduleSupabasePush()
    }

    func addCategory(title: String) -> DishCategory? {
        guard let category = DishCategory.normalized(title) else { return nil }
        let alreadyExists = allCategories.contains { $0.title == category.title }
        guard !alreadyExists else { return category }

        categories.append(category)
        persist()
        scheduleSupabasePush()
        return category
    }

    func canDeleteCategory(_ category: DishCategory) -> Bool {
        true
    }

    func dishCount(for category: DishCategory) -> Int {
        activeDishes.filter { $0.category == category }.count
    }

    func deleteCategory(_ category: DishCategory) {
        let now = Date()
        pendingDeletedCategoryTitles.insert(category.title)
        categories.removeAll { $0 == category }

        for index in dishes.indices where dishes[index].category == category {
            dishes[index].category = .other
            dishes[index].updatedAt = now
        }

        if dishes.contains(where: { $0.category == .other }) {
            ensureCategory(.other)
        }

        persist()
        scheduleSupabaseCategoryDelete(category)
        scheduleSupabasePush()
    }

    func deleteDish(_ dish: Dish) {
        guard let index = dishes.firstIndex(where: { $0.id == dish.id }) else { return }
        dishes[index].isArchived = true
        dishes[index].updatedAt = Date()
        for index in mealPlans.indices {
            mealPlans[index].dishIDs.removeAll { $0 == dish.id }
            mealPlans[index].updatedAt = Date()
        }
        mealPlans.removeAll { $0.dishIDs.isEmpty && $0.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        persist()
        scheduleSupabasePush()
    }

    func toggleFavorite(_ dish: Dish) {
        var updated = dish
        updated.isFavorite.toggle()
        updateDish(updated)
    }

    func saveMealPlan(for date: Date, dishIDs: Set<UUID>, note: String) {
        let normalizedDate = calendar.startOfDayNormalized(for: date)
        let now = Date()
        let orderedIDs = activeDishes.compactMap { dishIDs.contains($0.id) ? $0.id : nil }

        if let index = mealPlans.firstIndex(where: { calendar.startOfDayNormalized(for: $0.date) == normalizedDate }) {
            mealPlans[index].dishIDs = orderedIDs
            mealPlans[index].note = note
            mealPlans[index].updatedAt = now
        } else {
            let plan = MealPlan(date: normalizedDate, dishIDs: orderedIDs, note: note, createdAt: now, updatedAt: now)
            mealPlans.append(plan)
        }

        mealPlans.removeAll { plan in
            plan.dishIDs.isEmpty && plan.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        normalizeMealPlans()
        persist()
        scheduleSupabasePush()
    }

    func deleteMealPlan(for date: Date) {
        let normalizedDate = calendar.startOfDayNormalized(for: date)
        let deletedPlan = mealPlans.first { calendar.startOfDayNormalized(for: $0.date) == normalizedDate }
        mealPlans.removeAll { calendar.startOfDayNormalized(for: $0.date) == normalizedDate }
        normalizeMealPlans()
        persist()

        if let deletedPlan {
            pendingDeletedMealPlanDates.insert(normalizedDate)
            scheduleSupabaseMealPlanDelete(deletedPlan)
        }
    }

    func dishNames(for date: Date) -> [String] {
        guard let plan = mealPlan(for: date) else { return [] }
        return dishes(in: plan).map(\.name)
    }

    func upcomingMealPlans(from date: Date, count: Int = 7) -> [MealPlan] {
        let start = calendar.startOfDayNormalized(for: date)
        return sortedMealPlans
            .filter { calendar.startOfDayNormalized(for: $0.date) >= start }
            .prefix(count)
            .map { $0 }
    }

    func monthHasPlan(_ date: Date) -> Bool {
        mealPlan(for: date) != nil
    }

    func plans(for monthDate: Date) -> [MealPlan] {
        let month = calendar.startOfMonth(for: monthDate)
        guard let monthInterval = calendar.dateInterval(of: .month, for: month) else { return [] }
        return mealPlans.filter { monthInterval.contains($0.date) }
    }

    func monthDays(for referenceDate: Date) -> [Date?] {
        let monthStart = calendar.startOfMonth(for: referenceDate)
        guard let monthInterval = calendar.dateInterval(of: .month, for: monthStart),
              let dayRange = calendar.range(of: .day, in: .month, for: monthStart) else {
            return []
        }

        let firstWeekday = calendar.component(.weekday, from: monthStart)
        let offset = (firstWeekday - calendar.firstWeekday + 7) % 7
        var items: [Date?] = Array(repeating: nil, count: offset)

        for day in dayRange {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: monthInterval.start) {
                items.append(date)
            }
        }

        return items
    }

    func monthTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = calendar
        formatter.dateFormat = "yyyy年M月"
        return formatter.string(from: date)
    }

    func shortDateString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = calendar
        formatter.dateFormat = "M月d日 EEEE"
        return formatter.string(from: date)
    }

    func saveSupabaseConfig(_ config: SupabaseConfig) {
        supabaseConfig = config
        supabaseConfig.save()
        syncMessage = config.isConfigured ? "Supabase 已配置" : "Supabase 未配置"

        if config.isConfigured {
            startAutoSync()
        } else {
            stopAutoSync()
        }
    }

    func createSupabaseHouseholdCredentials() {
        var config = supabaseConfig
        if UUID(uuidString: config.householdID) == nil {
            config.householdID = SupabaseConfig.newHouseholdID()
        }
        if config.householdToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            config.householdToken = SupabaseConfig.newHouseholdToken()
        }
        saveSupabaseConfig(config)
    }

    func syncWithSupabase() async {
        await syncWithSupabase(isAutomatic: false)
    }

    func startAutoSync() {
        guard supabaseConfig.isConfigured else {
            stopAutoSync()
            return
        }

        guard autoSyncTask == nil else { return }

        let pollingInterval = supabasePollingIntervalNanoseconds
        autoSyncTask = Task { [weak self] in
            await self?.syncWithSupabase(isAutomatic: true)

            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: pollingInterval)
                } catch {
                    break
                }

                guard !Task.isCancelled else { break }
                await self?.syncWithSupabase(isAutomatic: true)
            }
        }
    }

    func stopAutoSync() {
        autoSyncTask?.cancel()
        autoSyncTask = nil
    }

    private func syncWithSupabase(isAutomatic: Bool) async {
        guard supabaseConfig.isConfigured else {
            if !isAutomatic {
                syncMessage = "请先填写 Supabase 配置"
            }
            return
        }

        guard !isSupabaseRequestInFlight else {
            if !isAutomatic {
                syncMessage = "同步正在进行中..."
            }
            return
        }

        isSupabaseRequestInFlight = true
        defer {
            isSupabaseRequestInFlight = false

            if needsSupabasePushAfterInFlight {
                needsSupabasePushAfterInFlight = false
                scheduleSupabasePush()
            }
        }

        if !isAutomatic {
            syncMessage = "正在同步 Supabase..."
        }

        do {
            let service = SupabaseSyncService(config: supabaseConfig)
            try await service.ensureHousehold()
            let remoteSnapshot = try await service.fetchSnapshot()
            merge(remoteSnapshot)
            normalizeMealPlans()
            persist()
            try await service.pushSnapshot(dishes: dishes, mealPlans: mealPlans, categories: allCategories)
            syncMessage = "\(isAutomatic ? "自动同步完成" : "同步完成")：\(shortTimeString(for: Date()))"
        } catch {
            syncMessage = error.localizedDescription
        }
    }

    func persist() {
        do {
            try Self.saveSnapshot(AppSnapshot(dishes: dishes, mealPlans: mealPlans, categories: allCategories), to: storageURL)
        } catch {
            print("Failed to save EatWhat snapshot: \(error)")
        }
    }

    private func scheduleSupabasePush() {
        guard supabaseConfig.isConfigured else { return }

        pendingPushTask?.cancel()
        let debounceDelay = supabasePushDebounceNanoseconds
        pendingPushTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: debounceDelay)
            } catch {
                return
            }

            await self?.pushLocalSnapshotToSupabase()
        }
    }

    private func scheduleSupabaseMealPlanDelete(_ mealPlan: MealPlan) {
        guard supabaseConfig.isConfigured else { return }

        Task {
            do {
                let service = SupabaseSyncService(config: supabaseConfig)
                try await service.deleteMealPlan(mealPlan)
                pendingDeletedMealPlanDates.remove(calendar.startOfDayNormalized(for: mealPlan.date))
                syncMessage = "删除已同步：\(shortTimeString(for: Date()))"
            } catch {
                syncMessage = error.localizedDescription
            }
        }
    }

    private func scheduleSupabaseCategoryDelete(_ category: DishCategory) {
        guard supabaseConfig.isConfigured else { return }

        Task {
            do {
                let service = SupabaseSyncService(config: supabaseConfig)
                try await service.deleteCategory(category)
                pendingDeletedCategoryTitles.remove(category.title)
                syncMessage = "分类删除已同步：\(shortTimeString(for: Date()))"
            } catch {
                syncMessage = error.localizedDescription
            }
        }
    }

    private func pushLocalSnapshotToSupabase() async {
        guard !isSupabaseRequestInFlight else {
            needsSupabasePushAfterInFlight = true
            return
        }

        isSupabaseRequestInFlight = true
        defer {
            isSupabaseRequestInFlight = false

            if needsSupabasePushAfterInFlight {
                needsSupabasePushAfterInFlight = false
                scheduleSupabasePush()
            }
        }

        do {
            let service = SupabaseSyncService(config: supabaseConfig)
            try await service.ensureHousehold()
            try await service.pushSnapshot(dishes: dishes, mealPlans: mealPlans, categories: allCategories)
            syncMessage = "已同步：\(shortTimeString(for: Date()))"
        } catch {
            syncMessage = error.localizedDescription
        }
    }

    private func merge(_ snapshot: AppSnapshot) {
        for remoteDish in snapshot.dishes {
            if let index = dishes.firstIndex(where: { $0.id == remoteDish.id }) {
                if remoteDish.updatedAt > dishes[index].updatedAt {
                    dishes[index] = remoteDish
                }
            } else {
                dishes.append(remoteDish)
            }
        }

        let remoteCategories = snapshot.categories.filter { !pendingDeletedCategoryTitles.contains($0.title) }
        categories = Self.mergedCategories(categories + remoteCategories, dishes: dishes)

        for remotePlan in snapshot.mealPlans {
            let normalizedRemoteDate = calendar.startOfDayNormalized(for: remotePlan.date)
            guard !pendingDeletedMealPlanDates.contains(normalizedRemoteDate) else { continue }

            if let index = mealPlans.firstIndex(where: { $0.id == remotePlan.id }) {
                if remotePlan.updatedAt > mealPlans[index].updatedAt {
                    mealPlans[index] = remotePlan
                }
                continue
            }

            if let index = mealPlans.firstIndex(where: { calendar.startOfDayNormalized(for: $0.date) == normalizedRemoteDate }) {
                if remotePlan.updatedAt > mealPlans[index].updatedAt {
                    mealPlans[index] = remotePlan
                }
            } else {
                mealPlans.append(remotePlan)
            }
        }

        normalizeMealPlans()
    }

    private func shortTimeString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }

    private func ensureCategory(_ category: DishCategory) {
        if !categories.contains(where: { $0.title == category.title }) {
            categories.append(category)
        }
    }

    private func normalizeMealPlans() {
        mealPlans = Self.uniqueMealPlans(mealPlans, calendar: calendar)
    }

    private static func mergedCategories(_ categories: [DishCategory], dishes: [Dish]) -> [DishCategory] {
        var result: [DishCategory] = []

        for category in categories + dishes.map(\.category) {
            if !result.contains(where: { $0.title == category.title }) {
                result.append(category)
            }
        }

        return result.sorted { lhs, rhs in
            let lhsDefaultIndex = DishCategory.defaults.firstIndex(of: lhs)
            let rhsDefaultIndex = DishCategory.defaults.firstIndex(of: rhs)

            switch (lhsDefaultIndex, rhsDefaultIndex) {
            case let (.some(lhsIndex), .some(rhsIndex)):
                return lhsIndex < rhsIndex
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            case (.none, .none):
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }
        }
    }

    private static func uniqueMealPlans(_ mealPlans: [MealPlan], calendar: Calendar) -> [MealPlan] {
        var resultByDate: [Date: MealPlan] = [:]

        for mealPlan in mealPlans {
            let date = calendar.startOfDayNormalized(for: mealPlan.date)
            if let existing = resultByDate[date], existing.updatedAt >= mealPlan.updatedAt {
                continue
            }
            resultByDate[date] = mealPlan
        }

        return resultByDate.values.sorted { $0.date < $1.date }
    }

    private static func loadSnapshot(from url: URL) throws -> AppSnapshot {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(AppSnapshot.self, from: data)
    }

    private static func saveSnapshot(_ snapshot: AppSnapshot, to url: URL) throws {
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: nil)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(snapshot)
        try data.write(to: url, options: [.atomic])
    }

    private static func sampleSnapshot() -> AppSnapshot {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let dayAfterTomorrow = calendar.date(byAdding: .day, value: 2, to: today) ?? today

        let dishes: [Dish] = [
            Dish(name: "番茄炒蛋", category: .vegetable, notes: "少油一点", isFavorite: true),
            Dish(name: "红烧排骨", category: .meat, notes: "提前焯水", isFavorite: true),
            Dish(name: "清炒西兰花", category: .vegetable, notes: "蒜末提香"),
            Dish(name: "紫菜蛋花汤", category: .soup, notes: ""),
            Dish(name: "扬州炒饭", category: .staple, notes: ""),
            Dish(name: "凉拌黄瓜", category: .coldDish, notes: "加蒜"),
        ]

        let mealPlans: [MealPlan] = [
            MealPlan(date: today, dishIDs: [dishes[0].id, dishes[3].id], note: "今天简单一点"),
            MealPlan(date: tomorrow, dishIDs: [dishes[1].id, dishes[2].id], note: "老婆想吃肉"),
            MealPlan(date: dayAfterTomorrow, dishIDs: [dishes[4].id, dishes[5].id], note: "周末轻松餐")
        ]

        return AppSnapshot(dishes: dishes, mealPlans: mealPlans, categories: DishCategory.defaults)
    }
}
