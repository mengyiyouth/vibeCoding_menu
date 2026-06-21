import SwiftUI

struct DishLibraryView: View {
    @EnvironmentObject private var store: AppStore
    @State private var searchText = ""
    @State private var selectedCategoryTitle = "全部"
    @State private var isCategoryPickerExpanded = false
    @State private var categoryPendingDeletion: DishCategory?
    @State private var presentedDish: Dish?
    @State private var showCreateSheet = false

    var body: some View {
        List {
            Section("分类") {
                categoryPicker
            }

            Section("菜品") {
                ForEach(filteredDishes) { dish in
                    Button {
                        presentedDish = dish
                    } label: {
                        DishRow(dish: dish)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            store.deleteDish(dish)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                    .swipeActions(edge: .leading) {
                        Button {
                            store.toggleFavorite(dish)
                        } label: {
                            Label(dish.isFavorite ? "取消常做" : "常做", systemImage: "star.fill")
                        }
                        .tint(.yellow)
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "搜索菜名")
        .navigationTitle("菜品库")
        .toolbar {
            Button {
                showCreateSheet = true
            } label: {
                Image(systemName: "plus")
            }
        }
        .sheet(isPresented: $showCreateSheet) {
            NavigationStack {
                DishEditorView(mode: .create)
            }
        }
        .sheet(item: $presentedDish) { dish in
            NavigationStack {
                DishEditorView(mode: .edit(dish))
            }
        }
        .alert("删除分类？", isPresented: isDeleteAlertPresented, presenting: categoryPendingDeletion) { category in
            Button("取消", role: .cancel) {
                categoryPendingDeletion = nil
            }
            Button("删除", role: .destructive) {
                deleteCategory(category)
            }
        } message: { category in
            Text(deleteMessage(for: category))
        }
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.snappy) {
                    isCategoryPickerExpanded.toggle()
                }
            } label: {
                HStack {
                    Text(selectedCategoryTitle)
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: isCategoryPickerExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isCategoryPickerExpanded {
                VStack(spacing: 0) {
                    categoryRow(title: "全部", category: nil)

                    ForEach(store.allCategories) { category in
                        Divider()
                        categoryRow(title: category.title, category: category)
                    }
                }
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .padding(.vertical, 2)
    }

    private func categoryRow(title: String, category: DishCategory?) -> some View {
        HStack(spacing: 10) {
            Button {
                selectedCategoryTitle = title
                withAnimation(.snappy) {
                    isCategoryPickerExpanded = false
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: selectedCategoryTitle == title ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selectedCategoryTitle == title ? Color.accentColor : Color.secondary)
                    Text(title)
                        .foregroundStyle(.primary)
                    Spacer()
                    if let category {
                        Text(categoryCountText(for: category))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if let category {
                Button {
                    categoryPendingDeletion = category
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.title3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("删除\(category.title)")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var filteredDishes: [Dish] {
        store.activeDishes.filter { dish in
            let matchesSearch = searchText.isEmpty || dish.name.localizedCaseInsensitiveContains(searchText) || dish.notes.localizedCaseInsensitiveContains(searchText)
            let matchesCategory = selectedCategoryTitle == "全部" || selectedCategoryTitle == dish.category.title
            return matchesSearch && matchesCategory
        }
    }

    private var isDeleteAlertPresented: Binding<Bool> {
        Binding(
            get: { categoryPendingDeletion != nil },
            set: { isPresented in
                if !isPresented {
                    categoryPendingDeletion = nil
                }
            }
        )
    }

    private func deleteCategory(_ category: DishCategory) {
        if selectedCategoryTitle == category.title {
            selectedCategoryTitle = "全部"
        }

        store.deleteCategory(category)
        categoryPendingDeletion = nil
    }

    private func deleteMessage(for category: DishCategory) -> String {
        let count = store.dishCount(for: category)
        if count == 0 {
            return "确定删除“\(category.title)”吗？"
        }

        return "确定删除“\(category.title)”吗？这个分类下的 \(count) 道菜会移动到“其他”。"
    }

    private func categoryCountText(for category: DishCategory) -> String {
        let count = store.dishCount(for: category)
        return count == 0 ? "暂无" : "\(count) 道"
    }
}

private struct DishRow: View {
    let dish: Dish

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: dish.category.symbolName)
                .foregroundStyle(Color.accentColor)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(dish.name)
                        .foregroundStyle(.primary)
                    if dish.isFavorite {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                            .font(.caption)
                    }
                }
                Text(dish.category.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !dish.notes.isEmpty {
                    Text(dish.notes)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }
}
