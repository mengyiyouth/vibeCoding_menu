import SwiftUI

struct DishEditorView: View {
    enum Mode {
        case create
        case edit(Dish)
    }

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let mode: Mode

    @State private var name: String = ""
    @State private var category: DishCategory = .other
    @State private var notes: String = ""
    @State private var isFavorite = false
    @State private var newCategoryTitle = ""

    var body: some View {
        Form {
            Section("基本信息") {
                TextField("菜名", text: $name)
                Picker("分类", selection: $category) {
                    ForEach(store.allCategories) { item in
                        Text(item.title).tag(item)
                    }
                }
                Toggle("标记为常做", isOn: $isFavorite)
            }

            Section("新增分类") {
                HStack {
                    TextField("例如：早餐、周末菜、空气炸锅", text: $newCategoryTitle)
                    Button("添加") {
                        addCategory()
                    }
                    .disabled(newCategoryTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            Section("备注") {
                TextEditor(text: $notes)
                    .frame(minHeight: 120)
            }
        }
        .navigationTitle(title)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("保存") {
                    save()
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onAppear {
            loadIfNeeded()
        }
    }

    private var title: String {
        switch mode {
        case .create: return "新增菜品"
        case .edit: return "编辑菜品"
        }
    }

    private func loadIfNeeded() {
        switch mode {
        case .create:
            break
        case .edit(let dish):
            name = dish.name
            category = dish.category
            notes = dish.notes
            isFavorite = dish.isFavorite
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        switch mode {
        case .create:
            store.addDish(name: trimmedName, category: category, notes: notes.trimmingCharacters(in: .whitespacesAndNewlines), isFavorite: isFavorite)
        case .edit(let dish):
            var updated = dish
            updated.name = trimmedName
            updated.category = category
            updated.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            updated.isFavorite = isFavorite
            store.updateDish(updated)
        }
        dismiss()
    }

    private func addCategory() {
        guard let category = store.addCategory(title: newCategoryTitle) else { return }
        self.category = category
        newCategoryTitle = ""
    }
}
