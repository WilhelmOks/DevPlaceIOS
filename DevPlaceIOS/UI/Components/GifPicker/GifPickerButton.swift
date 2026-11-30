import SwiftUI
import DevPlaceSwiftSDK

struct GifPickerButton: View {
    let onAttach: (UploadResponse) -> Void

    @Environment(\.api) private var api

    @State private var isPresenting = false

    @ScaledMetric private var fontSize = 13

    var body: some View {
        if AppState.shared.giphyConfigured != false {
            Button {
                isPresenting = true
            } label: {
                Text("GIF")
                    .font(.system(size: fontSize, weight: .bold))
                    .fixedSize()
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .overlay {
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.FG_2, lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.FG_2)
            .accessibilityLabel(Text("Add GIF"))
            .task {
                await AppState.shared.loadGiphyConfiguredIfNeeded(api: api)
            }
            .sheet(isPresented: $isPresenting) {
                GifPickerView { upload in
                    onAttach(upload)
                }
                .presentationDetents([.medium, .large])
            }
        }
    }
}
