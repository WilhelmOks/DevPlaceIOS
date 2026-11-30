import Foundation
import Observation
import DevPlaceSwiftSDK

extension GifPickerView {
    @Observable final class ViewModel {
        let api: DevPlaceApi

        var query = ""
        var gifs: [GiphyGif] = []
        var isLoading = false
        var attachingId: String?
        var alertMessage: AlertMessage = .none()

        @ObservationIgnored private var searchTask: Task<Void, Never>?

        private let limit = 24
        private let searchDebounce: Duration = .milliseconds(350)

        init(api: DevPlaceApi) {
            self.api = api
        }

        var isAttaching: Bool {
            attachingId != nil
        }

        func loadTrending() async {
            guard gifs.isEmpty else { return }
            await loadGifs {
                try await self.api.trendingGifs(limit: self.limit)
            }
        }

        func queryChanged() {
            searchTask?.cancel()
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            searchTask = Task {
                try? await Task.sleep(for: searchDebounce)
                guard !Task.isCancelled else { return }
                if trimmed.isEmpty {
                    await loadGifs {
                        try await self.api.trendingGifs(limit: self.limit)
                    }
                } else {
                    await loadGifs {
                        try await self.api.searchGifs(query: trimmed, limit: self.limit)
                    }
                }
            }
        }

        func attach(_ gif: GiphyGif) async -> UploadResponse? {
            guard attachingId == nil else { return nil }
            attachingId = gif.id
            defer { attachingId = nil }

            do {
                let title = gif.title.isEmpty ? nil : gif.title
                return try await api.attachGif(id: gif.id, title: title)
            } catch {
                alertMessage = .presentedError(error)
                return nil
            }
        }

        private func loadGifs(_ operation: () async throws -> [GiphyGif]) async {
            isLoading = true
            defer { isLoading = false }

            do {
                gifs = try await operation()
            } catch {
                alertMessage = .presentedError(error)
            }
        }
    }
}
