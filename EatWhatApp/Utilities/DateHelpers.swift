import Foundation

extension Calendar {
    func startOfDayNormalized(for date: Date) -> Date {
        startOfDay(for: date)
    }

    func startOfMonth(for date: Date) -> Date {
        let components = dateComponents([.year, .month], from: date)
        return self.date(from: components) ?? startOfDay(for: date)
    }

    func addMonths(_ value: Int, to date: Date) -> Date {
        self.date(byAdding: .month, value: value, to: date) ?? date
    }
}

extension Date {
    var dayKey: Date {
        Calendar.current.startOfDay(for: self)
    }

    var monthKey: Date {
        Calendar.current.startOfMonth(for: self)
    }
}

