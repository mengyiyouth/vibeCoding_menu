import SwiftUI

struct DayPlanEditorView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let date: Date

    @State private var selectedDishIDs: Set<UUID> = []
    @State private var note: String = ""

    var body: some View {
        Form {
            Section("日期") {
                Text(store.shortDateString(for: date))
                Text(lastModifiedText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if isPastDate {
                    Label("过去日期的菜单只可查看，不能修改。", systemImage: "lock.fill")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("选择菜品") {
                if store.activeDishes.isEmpty {
                    Text("先去菜品库录入菜品吧。")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.activeDishes) { dish in
                        Button {
                            toggle(dish.id)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(dish.name)
                                        .foregroundStyle(.primary)
                                    Text(dish.category.title)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: selectedDishIDs.contains(dish.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selectedDishIDs.contains(dish.id) ? Color.accentColor : Color.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(isPastDate)
                    }
                }
            }

            Section("备注") {
                TextEditor(text: $note)
                    .frame(minHeight: 120)
                    .disabled(isPastDate)
            }

            if !isPastDate, let existing = store.mealPlan(for: date), !existing.dishIDs.isEmpty || !existing.note.isEmpty {
                Section {
                    Button(role: .destructive) {
                        store.deleteMealPlan(for: date)
                        dismiss()
                    } label: {
                        Text("删除当天菜单")
                    }
                }
            }
        }
        .navigationTitle("编辑菜单")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("保存") {
                    guard !isPastDate else { return }
                    store.saveMealPlan(for: date, dishIDs: selectedDishIDs, note: note.trimmingCharacters(in: .whitespacesAndNewlines))
                    dismiss()
                }
                .disabled(isPastDate)
            }
        }
        .onAppear {
            let existing = store.mealPlan(for: date)
            selectedDishIDs = Set(existing?.dishIDs ?? [])
            note = existing?.note ?? ""
        }
    }

    private var isPastDate: Bool {
        Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: Date())
    }

    private var lastModifiedText: String {
        guard let updatedAt = store.mealPlan(for: date)?.updatedAt else {
            return "最后修改于: 尚未保存"
        }

        return "最后修改于: \(localTimeString(from: updatedAt))"
    }

    private func localTimeString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        return formatter.string(from: date)
    }

    private func toggle(_ id: UUID) {
        guard !isPastDate else { return }

        if selectedDishIDs.contains(id) {
            selectedDishIDs.remove(id)
        } else {
            selectedDishIDs.insert(id)
        }
    }
}
