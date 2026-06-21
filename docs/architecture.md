# Architecture

## Suggested Stack

- `SwiftUI` for interface
- `SwiftData` for local persistence
- `MVVM` for app structure

## Modules

- `App`
- `Features/Dishes`
- `Features/Calendar`
- `Features/MealPlan`
- `Features/Settings`
- `Shared/Components`
- `Shared/Models`
- `Shared/Utilities`

## View Model Responsibilities

- Fetch dishes
- Filter by category and search text
- Create or update daily meal plans
- Keep selected date state in sync

## Persistence Shape

- `Dish`
- `MealPlan`
- `MealPlanItem`
- `Category`

## Recommended File Tree

```text
EatWhat/
  EatWhatApp.swift
  App/
  Features/
    Dishes/
    Calendar/
    MealPlan/
    Settings/
  Shared/
    Models/
    Components/
    Utilities/
  Resources/
  docs/
```

