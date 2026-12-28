import SwiftUI

/// App iPhone "vỏ" tối thiểu. Chỉ để chứa app Apple Watch khi cài thử bằng Sideloadly/AltStore.
/// Không có tính năng dẫn đường ở đây: mọi thứ chạy trên đồng hồ.
@main
struct VietNavPhoneApp: App {
    var body: some Scene {
        WindowGroup { PhoneHomeView() }
    }
}

struct PhoneHomeView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "applewatch")
                .font(.system(size: 56))
            Text("VietNav")
                .font(.largeTitle.bold())
            Text("App dẫn đường chạy trên Apple Watch. Mở VietNav trên đồng hồ để dùng.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Text("Bản thử. App này chỉ dùng để cài app đồng hồ.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(24)
    }
}
