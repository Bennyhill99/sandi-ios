import FamilyControls
import Foundation
import ManagedSettings

/// Blocks the apps the user picked (e.g. banking apps) using Apple's Screen Time API.
@MainActor
final class AppBlocker: ObservableObject {
    @Published var selection: FamilyActivitySelection { didSet { save() } }
    @Published private(set) var isAuthorized = false
    @Published private(set) var isBlocking = false

    private let store = ManagedSettingsStore(named: ManagedSettingsStore.Name("sandi.emergency"))
    private static let selectionKey = "sandi.blockedApps"

    init() {
        selection = UserDefaults.standard.data(forKey: Self.selectionKey)
            .flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } ?? FamilyActivitySelection()
        isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
        isBlocking = store.shield.applications != nil
    }

    var pickedCount: Int { selection.applicationTokens.count + selection.categoryTokens.count }

    func requestAuthorization() async {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        } catch {
            // The user declined, or the app lacks the Family Controls entitlement.
        }
        isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
    }

    func block() {
        guard isAuthorized else { return }
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty
            ? nil : .specific(selection.categoryTokens)
        isBlocking = true
    }

    func unblock() {
        store.clearAllSettings()
        isBlocking = false
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(selection), forKey: Self.selectionKey)
    }
}
