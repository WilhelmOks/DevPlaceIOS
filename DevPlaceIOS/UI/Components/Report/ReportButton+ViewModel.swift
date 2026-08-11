import Foundation
import Observation
import DevPlaceSwiftSDK

extension ReportButton {
    @Observable final class ViewModel {
        let targetType: TargetType
        let targetId: String
        let api: DevPlaceApi
        
        let detailCharacterLimit = DevPlaceConstants.maxReportDetailLength
        
        var reasons: [ReportReason] = []
        var isLoadingReasons = false
        var didFailToLoadReasons = false
        var selectedReasonKey: String?
        var detail = ""
        var isSubmitting = false
        var didReport = false
        var alertMessage: AlertMessage = .none()
        
        init(
            targetType: TargetType,
            targetId: String,
            api: DevPlaceApi,
        ) {
            self.targetType = targetType
            self.targetId = targetId
            self.api = api
        }
        
        var targetNoun: String {
            targetType == .comment ? "comment" : "post"
        }
        
        var sheetTitle: String {
            "Report this \(targetNoun)"
        }
        
        var isDetailWithinLimit: Bool {
            TextCharacterCounter.numberOfCharacters(detail) <= detailCharacterLimit
        }
        
        var canSubmit: Bool {
            selectedReasonKey != nil && !isSubmitting && isDetailWithinLimit
        }
        
        func prepareForPresentation() {
            selectedReasonKey = nil
            detail = ""
            didReport = false
            alertMessage = .none()
        }
        
        func loadReasons() async {
            guard reasons.isEmpty, !isLoadingReasons else { return }
            isLoadingReasons = true
            didFailToLoadReasons = false
            defer { isLoadingReasons = false }
            
            do {
                reasons = try await api.reportReasons()
            } catch {
                didFailToLoadReasons = true
            }
        }
        
        func submit() async {
            guard let selectedReasonKey, !isSubmitting else { return }
            isSubmitting = true
            defer { isSubmitting = false }
            
            let trimmedDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
            
            do {
                try await api.report(
                    targetType: targetType,
                    targetId: targetId,
                    reason: selectedReasonKey,
                    detail: trimmedDetail.isEmpty ? nil : trimmedDetail,
                )
                didReport = true
            } catch {
                alertMessage = .presentedError(error)
            }
        }
    }
}
