import SwiftUI
import DevPlaceSwiftSDK

struct GifPickerView: View {
    let onSelect: (UploadResponse) -> Void

    @Environment(\.api) private var api

    var body: some View {
        GifPickerViewContent(
            viewModel: .init(api: api),
            onSelect: onSelect,
        )
    }
}

private struct GifPickerViewContent: View {
    @State var viewModel: GifPickerView.ViewModel
    let onSelect: (UploadResponse) -> Void

    @Environment(\.dismiss) private var dismiss

    @ScaledMetric private var cellMinWidth = 100

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: cellMinWidth), spacing: 8)]
    }

    var body: some View {
        NavigationStack {
            content()
                .screenStyle(bgColor: .BG_2)
                .navigationTitle(Text("Add a GIF"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") {
                            dismiss()
                        }
                    }
                }
                .searchable(
                    text: $viewModel.query,
                    placement: .navigationBarDrawer(displayMode: .always),
                    prompt: Text("Search GIFs"),
                )
                .onChange(of: viewModel.query) {
                    viewModel.queryChanged()
                }
                .task {
                    await viewModel.loadTrending()
                }
                .alert($viewModel.alertMessage)
        }
    }

    @ViewBuilder private func content() -> some View {
        ScrollView {
            if viewModel.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
            } else if viewModel.gifs.isEmpty {
                ContentUnavailableView(
                    "No GIFs",
                    systemImage: "magnifyingglass",
                    description: Text("Try a different search."),
                )
                .padding(.top, 40)
            } else {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(viewModel.gifs) { gif in
                        cell(gif: gif)
                    }
                }
                .padding(12)
            }
        }
        .scrollDismissesKeyboard(.immediately)
    }

    @ViewBuilder private func cell(gif: GiphyGif) -> some View {
        Button {
            Task {
                if let upload = await viewModel.attach(gif) {
                    onSelect(upload)
                    dismiss()
                }
            }
        } label: {
            Color.FG_2.opacity(0.08)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    AnimatedImage(url: URL(string: gif.previewUrl), sizing: .fill)
                }
                .overlay {
                    if viewModel.attachingId == gif.id {
                        ZStack {
                            Color.black.opacity(0.4)
                            ProgressView()
                                .tint(.white)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isAttaching)
        .accessibilityLabel(Text(gif.title.isEmpty ? "GIF" : gif.title))
    }
}

#Preview {
    GifPickerView(onSelect: { _ in })
        .environment(\.api, .mock)
}
