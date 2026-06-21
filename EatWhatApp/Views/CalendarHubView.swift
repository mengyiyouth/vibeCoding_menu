import SwiftUI

struct CalendarHubView: View {
    @EnvironmentObject private var store: AppStore
    @State private var monthAnchor: Date = Date()
    @State private var selectedDate: Date = Date()
    @State private var presentingEditor = false

    init(initialDate: Date = Date()) {
        _monthAnchor = State(initialValue: initialDate)
        _selectedDate = State(initialValue: initialDate)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                MonthCalendarView(
                    monthAnchor: $monthAnchor,
                    selectedDate: $selectedDate
                )
                summaryCard
            }
            .padding()
        }
        .navigationTitle("菜单")
        .toolbar {
            Button {
                presentingEditor = true
            } label: {
                Label("编辑", systemImage: "pencil")
            }
            .disabled(isSelectedDateInPast)
        }
        .sheet(isPresented: $presentingEditor) {
            NavigationStack {
                DayPlanEditorView(date: selectedDate)
            }
        }
    }

    private var isSelectedDateInPast: Bool {
        Calendar.current.startOfDay(for: selectedDate) < Calendar.current.startOfDay(for: Date())
    }

    private var summaryCard: some View {
        let plan = store.mealPlan(for: selectedDate)
        let dishes = plan.map { store.dishes(in: $0) } ?? []

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.shortDateString(for: selectedDate))
                        .font(.headline)
                    Text(plan == nil ? "还没有安排" : "当天已选菜品")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isSelectedDateInPast {
                    Text("只读")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(Capsule())
                } else {
                    Button("编辑") {
                        presentingEditor = true
                    }
                }
            }

            if isSelectedDateInPast {
                Label("过去日期的菜单已归档，不能再编辑。", systemImage: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if dishes.isEmpty {
                Text("这一天还没有选菜。")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(dishes) { dish in
                    HStack {
                        Image(systemName: dish.category.symbolName)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 24)
                        Text(dish.name)
                        Spacer()
                    }
                }
            }

            if let note = plan?.note, !note.isEmpty {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct MonthCalendarView: View {
    @EnvironmentObject private var store: AppStore
    @Binding var monthAnchor: Date
    @Binding var selectedDate: Date

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)

    private var weekdaySymbols: [String] {
        let symbols = calendar.shortStandaloneWeekdaySymbols
        let startIndex = calendar.firstWeekday - 1
        return Array(symbols[startIndex...]) + Array(symbols[..<startIndex])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button {
                    monthAnchor = calendar.addMonths(-1, to: monthAnchor)
                } label: {
                    Image(systemName: "chevron.left")
                }

                Spacer()

                Text(store.monthTitle(for: monthAnchor))
                    .font(.headline)

                Spacer()

                Button {
                    monthAnchor = calendar.addMonths(1, to: monthAnchor)
                } label: {
                    Image(systemName: "chevron.right")
                }
            }

            HStack {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(Array(store.monthDays(for: monthAnchor).enumerated()), id: \.offset) { _, maybeDate in
                    if let date = maybeDate {
                        DayCell(
                            date: date,
                            isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                            hasPlan: store.monthHasPlan(date),
                            isPast: calendar.startOfDay(for: date) < calendar.startOfDay(for: Date())
                        )
                        .onTapGesture {
                            selectedDate = date
                        }
                    } else {
                        Color.clear
                            .frame(height: 36)
                    }
                }
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let hasPlan: Bool
    let isPast: Bool

    var body: some View {
        VStack(spacing: 5) {
            Text("\(Calendar.current.component(.day, from: date))")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(isSelected ? Color.accentColor : Color.clear, in: Circle())
                .foregroundStyle(isSelected ? .white : .primary)
                .opacity(isPast && !isSelected ? 0.45 : 1)

            Circle()
                .fill(hasPlan ? Color.accentColor : Color.clear)
                .frame(width: 6, height: 6)
                .opacity(isPast && !isSelected ? 0.45 : 1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 2)
    }
}
