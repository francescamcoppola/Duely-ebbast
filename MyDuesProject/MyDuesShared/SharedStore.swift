//
//  SharedStore.swift
//  MyDues (app, widgets)
//
//  Data the app shares with its extensions through the App Group container. The extensions
//  never open the app's database: the app writes small, ready-to-show snapshots here.
//  • `WidgetSnapshot`: upcoming payments and the monthly total, for the widgets.
//

import Foundation

nonisolated enum SharedStore {
    static let appGroup = "group.com.francescamariacoppola.Duely"

    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    static func save<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults?.set(data, forKey: key)
    }
}

// MARK: - Widgets

/// Everything the widgets show, already worked out and translated by the app, so they follow
/// the app's language and need no database.
nonisolated struct WidgetSnapshot: Codable, Sendable {
    struct Payment: Codable, Hashable, Sendable {
        var name: String
        var date: Date
        var amount: Decimal
        /// A system color name: "red", "blue"… (see `SharedColor`).
        var color: String
    }

    /// Texts in the app's language.
    struct Labels: Codable, Sendable {
        var nextPayment: String
        var upcoming: String
        var perMonth: String
        var today: String
        var tomorrow: String
        /// "In %lld days" with the number already in place for 2…7 days, keyed by days.
        var inDays: [Int: String]
        var nothingDue: String
        var noSubscriptions: String
        var ofBudget: String
    }

    var currencyCode: String
    var localeIdentifier: String
    var monthlyTotal: Decimal
    var budget: Decimal?
    /// Next 31 days, soonest first.
    var upcoming: [Payment]
    var hasSubscriptions: Bool
    var labels: Labels
    var updated: Date

    static let key = "widgetSnapshot"

    static func load() -> WidgetSnapshot? { SharedStore.load(WidgetSnapshot.self, key: key) }
    func save() { SharedStore.save(self, key: Self.key) }

    var locale: Locale { Locale(identifier: localeIdentifier) }

    func payments(from date: Date, calendar: Calendar = .current) -> [Payment] {
        let start = calendar.startOfDay(for: date)
        return upcoming.filter { $0.date >= start }
    }

    /// "Today", "Tomorrow", "In 3 days" or a short date.
    func dueText(for paymentDate: Date, from now: Date, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                           to: calendar.startOfDay(for: paymentDate)).day ?? 0
        switch days {
        case ...0: return labels.today
        case 1: return labels.tomorrow
        default:
            if let text = labels.inDays[days] { return text }
            return paymentDate.formatted(.dateTime.day().month(.abbreviated).locale(locale))
        }
    }

    func format(_ amount: Decimal) -> String {
        amount.formatted(.currency(code: currencyCode).locale(locale))
    }
}
