import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @State private var activeSheet: HomeSheet?
    private let upcomingDayCount = 7

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                todayCard
                quickActions
                upcomingSection
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .sheet(item: $activeSheet) { sheet in
            NavigationStack {
                switch sheet {
                case .dishEditor:
                    DishEditorView(mode: .create)
                case .todayEditor(let date):
                    DayPlanEditorView(date: date)
                }
            }
        }
    }

    private var header: some View {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 EEEE"

        return VStack(alignment: .leading, spacing: 8) {
            Text("QQ menu")
                .font(.largeTitle.bold())
            Text(formatter.string(from: Date()))
                .foregroundStyle(.secondary)
        }
    }

    private var todayCard: some View {
        let today = Date()
        let plan = store.mealPlan(for: today)
        let dishes = plan.map { store.dishes(in: $0) } ?? []

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("今日菜单", systemImage: "sun.max.fill")
                    .font(.headline)
                Spacer()
                if plan != nil {
                    Text("已安排")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.15))
                        .clipShape(Capsule())
                } else {
                    Text("待选择")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.orange.opacity(0.15))
                        .clipShape(Capsule())
                }
            }

            if dishes.isEmpty {
                Text("今天还没有选菜，可以去菜单里选一下。")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(dishes) { dish in
                    HStack {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 8, height: 8)
                        Text(dish.name)
                        Spacer()
                        Text(dish.category.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let note = plan?.note, !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("快捷入口")
                .font(.headline)
            HStack(spacing: 12) {
                Button {
                    activeSheet = .dishEditor
                } label: {
                    quickActionCard(title: "新增菜品", systemImage: "plus.circle.fill", tint: .blue)
                }
                .buttonStyle(.plain)

                Button {
                    activeSheet = .todayEditor(Date())
                } label: {
                    quickActionCard(title: "今天选菜", systemImage: "calendar.badge.plus", tint: .green)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func quickActionCard(title: String, systemImage: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(tint)
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 110, alignment: .leading)
        .padding()
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var upcomingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("接下来 7 天")
                        .font(.headline)
                    Text("更远的安排放到菜单里看")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                NavigationLink {
                    CalendarHubView()
                } label: {
                    Label("菜单", systemImage: "calendar")
                        .font(.caption.weight(.semibold))
                }
            }

            VStack(spacing: 10) {
                ForEach(upcomingDates, id: \.self) { date in
                    NavigationLink {
                        CalendarHubView(initialDate: date)
                    } label: {
                        UpcomingDayRow(date: date)
                            .environmentObject(store)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var upcomingDates: [Date] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())

        return (0..<upcomingDayCount).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: start)
        }
    }
}

private enum HomeSheet: Identifiable {
    case dishEditor
    case todayEditor(Date)

    var id: String {
        switch self {
        case .dishEditor:
            return "dishEditor"
        case .todayEditor(let date):
            return "todayEditor-\(date.timeIntervalSince1970)"
        }
    }
}

private struct UpcomingDayRow: View {
    @EnvironmentObject private var store: AppStore

    let date: Date

    private var plan: MealPlan? {
        store.mealPlan(for: date)
    }

    private var dishes: [Dish] {
        plan.map { store.dishes(in: $0) } ?? []
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(dayTitle)
                    .font(.headline)
                Text(weekdayTitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 58, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                if dishes.isEmpty {
                    Text("未安排")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                } else {
                    Text(dishSummary)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)

                    if let note = plan?.note, !note.isEmpty {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer()
            statusBadge
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var statusBadge: some View {
        Text(dishes.isEmpty ? "待选" : "\(dishes.count) 道")
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background((dishes.isEmpty ? Color.orange : Color.green).opacity(0.15))
            .clipShape(Capsule())
    }

    private var dishSummary: String {
        let names = dishes.prefix(2).map(\.name).joined(separator: "、")
        if dishes.count > 2 {
            return "\(names) 等 \(dishes.count) 道"
        }
        return names
    }

    private var dayTitle: String {
        if Calendar.current.isDateInToday(date) {
            return "今天"
        }

        if Calendar.current.isDateInTomorrow(date) {
            return "明天"
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter.string(from: date)
    }

    private var weekdayTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date)
    }
}
