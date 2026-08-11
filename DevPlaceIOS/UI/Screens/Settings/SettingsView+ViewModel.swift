import Foundation
import Observation
import Combine

extension SettingsView {
    @Observable final class ViewModel {
        let api: DevPlaceApi
        
        var alertMessage: AlertMessage = .none()
        var accountDeletedConfirmationPresented = false
        
        init(api: DevPlaceApi) {
            self.api = api
        }
        
        func logOut() async {
            await PushNotificationManager.shared.unregisterForPushNotifications(api: api)
            UserSessionStore.shared.email = nil
            UserSessionStore.shared.password = nil
            AppState.shared.clear()
            try? await AppState.shared.loadFeed(api: api)
        }
        
        func deleteAccount(password: String) async {
            do {
                try await api.deleteAccount(password: password)
                await logOut()
                accountDeletedConfirmationPresented = true
            } catch {
                alertMessage = .presentedError(error)
            }
        }
    }
}
