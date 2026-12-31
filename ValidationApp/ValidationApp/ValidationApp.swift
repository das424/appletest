import SwiftUI

@main
struct ValidationApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 16) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.green)
                Text("GitHub macOS 编译验证成功")
                    .font(.title2.weight(.semibold))
                Text("这只是验证包。后续会替换为完整的 Apple Music Lite 功能。")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }
            .padding()
        }
    }
}
