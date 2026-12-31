import SwiftUI

struct ContentView: View {
    @StateObject private var model = AppModel()

    var body: some View {
        TabView {
            NavigationStack { LibraryView(model: model) }
                .tabItem { Label("资料库", systemImage: "music.note.list") }
            NavigationStack { SearchView(model: model) }
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
            NavigationStack { NASView(model: model) }
                .tabItem { Label("NAS", systemImage: "externaldrive") }
            NavigationStack { DownloadsView(model: model) }
                .tabItem { Label("下载", systemImage: "arrow.down.circle") }
            NavigationStack { SettingsView(model: model) }
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
        .task { await model.bootstrap() }
        .alert("提示", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("确定", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}

struct LibraryView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        List {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Apple Music 资料库")
                            .font(.headline)
                        Text(model.statusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        model.shuffleLibrary()
                    } label: {
                        Label("随机", systemImage: "shuffle")
                    }
                    .buttonStyle(.bordered)
                }
            }

            if model.libraryTracks.isEmpty {
                ContentUnavailableView("资料库为空", systemImage: "music.note", description: Text("请先登录 Apple Music，或下拉重新读取"))
            } else {
                ForEach(model.libraryTracks) { track in
                    TrackRow(track: track) {
                        await model.play(track)
                    }
                }
            }
        }
        .navigationTitle("资料库")
        .refreshable { await model.loadLibrary() }
        .overlay { if model.isBusy { ProgressView().controlSize(.large) } }
    }
}

struct SearchView: View {
    @ObservedObject var model: AppModel
    @State private var query = ""

    var body: some View {
        List {
            Section {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("搜索歌曲、艺术家或专辑", text: $query)
                        .textInputAutocapitalization(.never)
                        .submitLabel(.search)
                        .onSubmit { Task { await model.search(term: query) } }
                    Button("搜索") { Task { await model.search(term: query) } }
                        .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            ForEach(model.searchTracks) { track in
                TrackRow(track: track) {
                    await model.play(track)
                }
            }
        }
        .navigationTitle("搜索")
        .overlay {
            if model.isBusy { ProgressView().controlSize(.large) }
            else if !query.isEmpty && model.searchTracks.isEmpty {
                ContentUnavailableView("没有结果", systemImage: "music.note", description: Text("输入关键词后点击搜索"))
            }
        }
    }
}

struct NASView: View {
    @ObservedObject var model: AppModel
    @State private var showingAdd = false

    var body: some View {
        List {
            if model.nasConfigs.isEmpty {
                ContentUnavailableView("还没有 NAS", systemImage: "externaldrive", description: Text("添加一个提供 apple-music.json 的 HTTP 或 WebDAV 地址"))
            }
            ForEach(model.nasConfigs) { config in
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(config.name).font(.headline)
                            Text(config.baseURL).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("读取") { Task { await model.loadNAS(config) } }
                            .buttonStyle(.borderedProminent)
                    }
                    ForEach(model.nasTracks[config.id] ?? []) { track in
                        TrackRow(track: track, showsDownload: true) {
                            await model.play(track, config: config)
                        } onDownload: {
                            _ = try? await model.download(track, config: config)
                        }
                    }
                } header: {
                    Text("\(config.name) · \(model.nasTracks[config.id]?.count ?? 0) 首")
                }
                .swipeActions {
                    Button("删除", role: .destructive) { model.removeNAS(config) }
                }
            }
        }
        .navigationTitle("NAS 音乐")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingAdd = true } label: { Label("添加 NAS", systemImage: "plus") }
            }
        }
        .sheet(isPresented: $showingAdd) {
            AddNASView { config, password in
                model.addNAS(config, password: password)
                showingAdd = false
                Task { await model.loadNAS(config) }
            }
        }
    }
}

struct DownloadsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        List {
            if model.downloadedTracks.isEmpty {
                ContentUnavailableView("没有下载内容", systemImage: "arrow.down.circle", description: Text("在 NAS 页面点击下载即可保存到本机"))
            }
            ForEach(model.downloadedTracks) { item in
                HStack(spacing: 12) {
                    Image(systemName: "waveform")
                        .font(.title3)
                        .foregroundStyle(Color.accentColor)
                    VStack(alignment: .leading) {
                        Text(item.title).lineLimit(1)
                        Text(item.artist).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { model.playDownloaded(item) } label: {
                        Image(systemName: "play.fill")
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .navigationTitle("本地下载")
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            Section("Apple Music") {
                Button("请求 Apple Music 权限") {
                    Task {
                        do {
                            try await model.appleMusic.requestAuthorization()
                            model.statusMessage = "Apple Music 权限已授权"
                        } catch {
                            model.errorMessage = error.localizedDescription
                        }
                    }
                }
                Button("重置资料库中的我喜欢", role: .destructive) {
                    Task { await model.resetFavorites() }
                }
                Text("Apple Music 曲目受系统 DRM 保护，应用只调用系统播放，不能把它导出成普通音频文件。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("运行状态") {
                LabeledContent("状态", value: model.statusMessage)
                if model.player.isPlaying {
                    Button("停止播放") { model.player.stop() }
                }
            }
            Section("NAS 清单格式") {
                Text("在 NAS 上放置 apple-music.json。格式为 { \"tracks\": [{ \"id\": \"1\", \"title\": \"歌名\", \"artist\": \"歌手\", \"file\": \"music/song.m4a\" }] }。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("设置")
    }
}

struct TrackRow: View {
    let track: Track
    var showsDownload = false
    let onPlay: () async -> Void
    var onDownload: (() async -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: track.artworkURL) { phase in
                switch phase {
                case .success(let image): image.resizable().scaledToFill()
                default: Image(systemName: "music.note").frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: 48, height: 48)
            .background(.quaternary)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title).font(.body).lineLimit(1)
                Text("\(track.artist) · \(track.displaySource)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if showsDownload, let onDownload {
                Button { Task { await onDownload() } } label: {
                    Image(systemName: "arrow.down.circle")
                }
                .buttonStyle(.plain)
            }
            Button { Task { await onPlay() } } label: {
                Image(systemName: "play.circle.fill")
                    .font(.title3)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 3)
    }
}

struct AddNASView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var baseURL = ""
    @State private var username = ""
    @State private var password = ""
    @State private var manifestPath = "apple-music.json"
    let onSave: (NASConfig, String) -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField("名称", text: $name)
                TextField("地址，例如 https://nas.example.com/music/", text: $baseURL)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                TextField("用户名（可选）", text: $username)
                    .textInputAutocapitalization(.never)
                SecureField("密码（可选）", text: $password)
                TextField("清单路径", text: $manifestPath)
                    .textInputAutocapitalization(.never)
                Text("NAS 需要提供一个 JSON 清单，音频文件可以使用相对路径。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("添加 NAS")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let config = NASConfig(name: name.isEmpty ? "NAS" : name, baseURL: baseURL, username: username, manifestPath: manifestPath)
                        onSave(config, password)
                    }
                    .disabled(URL(string: baseURL) == nil)
                }
            }
        }
    }
}
