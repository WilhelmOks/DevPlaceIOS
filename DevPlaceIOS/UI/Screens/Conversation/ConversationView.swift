import SwiftUI
import DevPlaceSwiftSDK

struct ConversationView: View {
    let otherUser: User

    @Environment(\.api) var api

    var body: some View {
        ConversationViewContent(viewModel: .init(otherUser: otherUser, api: api))
    }
}

private struct ConversationViewContent: View {
    @State var viewModel: ConversationView.ViewModel

    @Environment(\.scenePhase) private var scenePhase

    @State private var isAtBottom = true

    @State private var scrollPosition = ScrollPosition(edge: .bottom)

    @FocusState private var isInputFocused: Bool

    @State private var attachmentsResetToken = 0

    @State private var scrollViewWidth: CGFloat = 0

    @State private var messagePendingDeletion: Message?

    private let horizontalInset: CGFloat = 12
    private let bubbleOppositeEdgeGap: CGFloat = 48

    private var bubbleMaxWidth: CGFloat {
        guard scrollViewWidth > 0 else { return 300 }
        return max(scrollViewWidth - horizontalInset * 2 - bubbleOppositeEdgeGap, 120)
    }

    var body: some View {
        VStack(spacing: 0) {
            messages()

            composer()
        }
        .environment(
            \.quoteComposer,
            QuoteComposer(isActive: true) { viewModel.draft += $0 },
        )
        .screenStyle(bgColor: .BG_2)
        .navigationTitle(Text(viewModel.otherUser.username))
        .navigationBarTitleDisplayMode(.inline)
        .alert($viewModel.alertMessage)
        .confirmationDialog(
            "Delete this message?",
            isPresented: Binding(
                get: { messagePendingDeletion != nil },
                set: { if !$0 { messagePendingDeletion = nil } },
            ),
            titleVisibility: .visible,
            presenting: messagePendingDeletion,
        ) { message in
            Button("Delete", role: .destructive) {
                Task { await viewModel.deleteMessage(message) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                reloadToolbarItem()
            }
        }
        .task {
            await viewModel.load()
            await viewModel.startRealtime()
        }
        .onDisappear {
            viewModel.stopRealtime()
            Task { await viewModel.deleteUnsubmittedAttachments() }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task {
                    await viewModel.load()
                    await viewModel.startRealtime()
                }
            } else {
                viewModel.stopRealtime()
            }
        }
        .onChange(of: viewModel.draft) {
            viewModel.userIsTyping()
        }
    }

    @ViewBuilder private func messages() -> some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(viewModel.messages) { message in
                    MessageBubbleView(
                        message: message,
                        maxBubbleWidth: bubbleMaxWidth,
                        onDelete: viewModel.canDeleteMessages ? { messagePendingDeletion = message } : nil,
                    )
                    .id(message.id)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, horizontalInset)
            .padding(.vertical, 16)
        }
        .scrollPosition($scrollPosition)
        .defaultScrollAnchor(.bottom)
        .scrollDismissesKeyboard(.interactively)
        .simultaneousGesture(
            TapGesture().onEnded {
                isInputFocused = false
            }
        )
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { newValue in
            scrollViewWidth = newValue
        }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            let distanceFromBottom = geometry.contentSize.height - geometry.contentInsets.top - geometry.containerSize.height - geometry.contentOffset.y
            return distanceFromBottom <= 80
        } action: { _, newValue in
            isAtBottom = newValue
        }
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentSize.height
        } action: { _, _ in
            if isAtBottom {
                scrollToBottom(animated: false)
            }
        }
        .overlay(alignment: .bottom) {
            Group {
                if viewModel.isOtherTyping {
                    TypingIndicatorView(username: viewModel.otherUser.username)
                        .padding(.bottom, 8)
                        .transition(.opacity)
                }
            }
            .animation(.snappy, value: viewModel.isOtherTyping)
        }
        .overlay(alignment: .bottomTrailing) {
            Group {
                if !isAtBottom {
                    scrollToBottomButton()
                }
            }
            .animation(.snappy, value: isAtBottom)
        }
    }

    private func scrollToBottom(animated: Bool) {
        if animated {
            withAnimation {
                scrollPosition.scrollTo(edge: .bottom)
            }
        } else {
            scrollPosition.scrollTo(edge: .bottom)
        }
    }

    @ViewBuilder private func scrollToBottomButton() -> some View {
        Button {
            scrollToBottom(animated: true)
        } label: {
            Label("Scroll to latest", systemImage: "chevron.down")
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.accentGradient(shape: .circle))
        .padding()
        .transition(.scale.combined(with: .opacity))
    }

    @ViewBuilder private func composer() -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .composerInput, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    TextField("Type a message…", text: $viewModel.draft, axis: .vertical)
                        .lineLimit(1...6)
                        .textFieldStyle(.devPlace(backgroundColor: .BG_0))
                        .focused($isInputFocused)
                        .alignmentGuide(.composerInput) { $0[.bottom] }

                    HStack(spacing: 8) {
                        CharacterCounterView(
                            text: viewModel.draft,
                            minCount: viewModel.minCharacterCount,
                            maxCount: DevPlaceConstants.maxDirectMessageLength,
                        )

                        if viewModel.attachments.isEmpty {
                            Spacer(minLength: 0)

                            HStack(spacing: 16) {
                                GifPickerButton { upload in
                                    viewModel.attachments = viewModel.attachments + [upload]
                                }

                                AttachmentUploaderView(
                                    isSmall: true,
                                    attachments: viewModel.attachments,
                                    onAttachmentsChange: { viewModel.attachments = $0 },
                                )
                                .id(attachmentsResetToken)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                }

                sendButton()
            }

            if !viewModel.attachments.isEmpty {
                AttachmentUploaderView(
                    attachments: viewModel.attachments,
                    onAttachmentsChange: { viewModel.attachments = $0 },
                )
                .id(attachmentsResetToken)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background {
            Color.BG_1.ignoresSafeArea()
        }
        .overlay(alignment: .top) {
            Divider()
        }
    }

    @ViewBuilder private func sendButton() -> some View {
        Button {
            Task {
                if await viewModel.send() {
                    attachmentsResetToken += 1
                }
            }
        } label: {
            if viewModel.isSending {
                ProgressView()
            } else {
                Label("Send message", systemImage: "paperplane.fill")
                    .labelStyle(.iconOnly)
            }
        }
        .buttonStyle(.accentGradient(shape: .circle))
        .disabled(!viewModel.canSend)
        .opacity(viewModel.canSend ? 1 : 0.4)
    }

    @ViewBuilder private func reloadToolbarItem() -> some View {
        if viewModel.isReloading {
            ProgressView()
        } else {
            Button {
                Task { await viewModel.reload() }
            } label: {
                Label("Reload", systemImage: "arrow.clockwise")
                    .labelStyle(.iconOnly)
            }
        }
    }
}

private extension VerticalAlignment {
    enum ComposerInputAlignment: AlignmentID {
        static func defaultValue(in dimensions: ViewDimensions) -> CGFloat {
            dimensions[.bottom]
        }
    }

    static let composerInput = VerticalAlignment(ComposerInputAlignment.self)
}

#Preview {
    NavigationStack {
        ConversationView(otherUser: .mockAlice)
    }
    .environment(\.api, .mock)
}
