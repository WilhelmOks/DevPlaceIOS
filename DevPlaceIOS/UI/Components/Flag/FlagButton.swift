import SwiftUI
import DevPlaceSwiftSDK

struct FlagButton: View {
    let targetType: TargetType
    let targetId: String
    let authorId: String
    
    @Environment(\.api) var api
    let appSettings = AppSettingsStore.shared
    
    private var isVisible: Bool {
        appSettings.showFlagButtons
            && AppState.shared.isLoggedIn
            && !AppState.shared.isCurrentUser(id: authorId)
    }
    
    var body: some View {
        if isVisible {
            FlagButtonContent(
                viewModel: .init(
                    targetType: targetType,
                    targetId: targetId,
                    api: api,
                )
            )
        }
    }
}

private struct FlagButtonContent: View {
    @State var viewModel: FlagButton.ViewModel
    
    @State private var isReporting = false
    @State private var showThankYou = false
    
    var body: some View {
        Button {
            viewModel.prepareForPresentation()
            isReporting = true
        } label: {
            Label("Flag \(viewModel.targetNoun)", systemImage: "flag")
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.FG_1)
        .sheet(isPresented: $isReporting) {
            FlagReportSheet(viewModel: viewModel)
        }
        .onChange(of: viewModel.didReport) { _, didReport in
            if didReport {
                showThankYou = true
            }
        }
        .alert(
            "Thank you",
            isPresented: $showThankYou,
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This \(viewModel.targetNoun) has been flagged for review.")
        }
    }
}

private struct FlagReportSheet: View {
    @Bindable var viewModel: FlagButton.ViewModel
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            content()
                .navigationTitle(viewModel.sheetTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            dismiss()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        if viewModel.isSubmitting {
                            ProgressView()
                        } else {
                            Button("Flag") {
                                Task {
                                    await viewModel.submit()
                                    if viewModel.didReport {
                                        dismiss()
                                    }
                                }
                            }
                            .disabled(!viewModel.canSubmit)
                        }
                    }
                }
                .task {
                    await viewModel.loadReasons()
                }
                .alert($viewModel.alertMessage)
        }
    }
    
    @ViewBuilder private func content() -> some View {
        if !viewModel.reasons.isEmpty {
            Form {
                reasonsSection()
                detailSection()
            }
        } else if viewModel.didFailToLoadReasons {
            failedToLoad()
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    
    @ViewBuilder private func failedToLoad() -> some View {
        ContentUnavailableView {
            Label("Couldn't load reasons", systemImage: "exclamationmark.triangle")
        } description: {
            Text("Please check your connection and try again.")
        } actions: {
            Button("Retry") {
                Task {
                    await viewModel.loadReasons()
                }
            }
        }
    }
    
    @ViewBuilder private func reasonsSection() -> some View {
        Section("Why are you flagging this \(viewModel.targetNoun)?") {
            ForEach(viewModel.reasons) { reason in
                let isSelected = viewModel.selectedReasonKey == reason.key
                Button {
                    viewModel.selectedReasonKey = reason.key
                } label: {
                    HStack {
                        Text(reason.label)
                            .foregroundStyle(Color.FG_1)
                        Spacer()
                        if isSelected {
                            Label("Selected", systemImage: "checkmark")
                                .labelStyle(.iconOnly)
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    .contentShape(.rect)
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
    
    @ViewBuilder private func detailSection() -> some View {
        Section {
            TextField(
                "Add any details for the moderators (optional)",
                text: $viewModel.detail,
                axis: .vertical,
            )
            .lineLimit(3...8)
        } header: {
            Text("Details")
        } footer: {
            HStack {
                Spacer()
                CharacterCounterView(
                    text: viewModel.detail,
                    maxCount: viewModel.detailCharacterLimit,
                )
            }
        }
    }
}

#Preview {
    FlagButton(targetType: .post, targetId: "1", authorId: "other-user")
        .environment(\.api, .mock)
}
