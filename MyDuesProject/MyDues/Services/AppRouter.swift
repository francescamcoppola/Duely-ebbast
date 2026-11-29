//
//  AppRouter.swift
//  MyDues
//
//  App-wide navigation state that outside events (notification taps) can change.
//

import SwiftUI
import UIKit
import UserNotifications
import Observation

@MainActor
@Observable
final class AppRouter {
    static let shared = AppRouter()

    var selectedTab: AppTab = .home
    var isCheckInPresented = false

    func handleNotification(identifier: String) {
        if identifier == NotificationIDs.checkIn {
            selectedTab = .home
            isCheckInPresented = true
        } else if identifier.hasPrefix(NotificationIDs.paymentPrefix) {
            selectedTab = .calendar
        } else if identifier.hasPrefix(NotificationIDs.deadlinePrefix) {
            selectedTab = .deadlines
        } else if identifier == ScanBackgroundActivity.finishedNotificationID {
            let model = EmailImportModel.shared
            model.revealResults()
            if model.presentsResultsOnHome { selectedTab = .home }
        }
    }
}

/// Receives notification taps (also on a cold launch) and shows banners while the app is open.
/// `nonisolated` + stateless, so it's safely `Sendable` and its conformance isn't tied to the main actor.
///
/// Uses the completion-handler variants on purpose, NOT the `async` ones: with `async`, Swift calls the
/// system's completion handler from a background thread once the method returns, and UIKit then updates
/// the state-restoration snapshot off the main thread and crashes
/// (`-[UIApplication _updateSnapshotAndStateRestorationWithAction:windowScene:]`).
/// Always call the completion handler on the main thread.
nonisolated final class NotificationCoordinator: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let shared = NotificationCoordinator()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        DispatchQueue.main.async {
            completionHandler([.banner, .list, .sound])
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let identifier = response.notification.request.identifier
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                AppRouter.shared.handleNotification(identifier: identifier)
            }
            completionHandler()
        }
    }
}

/// Sets the notification delegate before launch finishes, so a tap that launched the app is delivered.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = NotificationCoordinator.shared
        return true
    }
}
