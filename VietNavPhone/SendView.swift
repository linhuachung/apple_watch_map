import SwiftUI

/// Tìm điểm đến trên iPhone (hoặc dán link bản đồ) rồi gửi sang đồng hồ.
struct SendView: View {
    @StateObject private var sender = WatchSender()
    @State private var query = ""
    @State private var link = ""
    @State private var results: [Place] = []
    @State private var searching = false
    @State private var message = ""

    var body: some View {
        List {
            Section("Tìm điểm đến") {
                TextField("Tên hoặc địa chỉ", text: $query)
                    .submitLabel(.search)
                    .onSubmit { Task { await search(query) } }
            }

            Section("Từ link Google Maps") {
                PasteButton(payloadType: String.self) { strings in
                    guard let text = strings.first else { return }
                    Task { @MainActor in
                        link = text
                        await open(text)
                    }
                }
                TextField("Hoặc dán link, toạ độ", text: $link)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { Task { await open(link) } }
            }

            if !sender.status.isEmpty {
                Section { Label(sender.status, systemImage: "applewatch") }
            }
            if searching { ProgressView() }
            if !message.isEmpty { Text(message).foregroundStyle(.secondary) }

            if !results.isEmpty {
                Section("Chạm để gửi sang đồng hồ") {
                    ForEach(results) { p in
                        Button { sender.send(p) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.name).font(.headline)
                                if !p.subtitle.isEmpty {
                                    Text(p.subtitle).font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Tìm đường")
    }

    private func search(_ text: String) async {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        searching = true
        message = ""
        results = []
        results = await PlaceSearch.search(q, near: nil)
        searching = false
        if results.isEmpty { message = "Không tìm thấy" }
    }

    private func open(_ text: String) async {
        message = ""
        results = []
        var input = text
        if let url = SharedMapLink.firstURL(in: text), SharedMapLink.isShortLink(url) {
            searching = true
            let full = await Self.expand(url)
            searching = false
            guard let full else {
                message = "Không mở được link rút gọn. Kiểm tra mạng rồi thử lại."
                return
            }
            input = full.absoluteString
        }
        switch SharedMapLink.parse(input) {
        case .place(let p):
            results = [p]
        case .query(let q):
            query = q
            await search(q)
        case nil:
            message = "Không đọc được địa điểm từ nội dung này."
        }
    }

    /// Mở link rút gọn; URLSession tự theo chuyển hướng, ta lấy địa chỉ cuối.
    private static func expand(_ url: URL) async -> URL? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        let response = try? await URLSession.shared.data(for: request).1
        return response?.url
    }
}
