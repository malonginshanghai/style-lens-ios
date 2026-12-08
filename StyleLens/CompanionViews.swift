import SwiftUI
import SafariServices
import UniformTypeIdentifiers

struct SearchSheet: View {
    let l: Language
    let query: String
    let photo: Data?
    let region: Region
    @Environment(\.dismiss) private var dismiss
    @State private var editable = ""
    @State private var engine = SearchEngine.google
    @State private var site: Site?
    @State private var saveFile = false
    @State private var exportError = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(l.text("搜索引擎", "Search engine"), selection: $engine) {
                        ForEach(SearchEngine.allCases) { Text($0.rawValue).tag($0) }
                    }
                }
                Section {
                    TextField(l.text("搜索词", "Search terms"), text: $editable, axis: .vertical)
                        .lineLimit(2...4)
                    Button {
                        let query = boundedText(editable, 260)
                        if let url = engine.keywords(query) { site = Site(url: url) }
                    } label: { Label(l.text("搜索关键词", "Search keywords"), systemImage: "magnifyingglass") }
                        .disabled(editable.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } header: {
                    Text(l.text("文字搜索", "Keyword search"))
                } footer: {
                    Text(l.text("搜索词会交给所选引擎，可以先删除不想分享的内容。",
                                "Search terms go to the selected engine. Edit them before sharing."))
                }

                Section {
                    if photo != nil {
                        Button { saveFile = true } label: {
                            Label(region == .photo ? l.text("导出照片到文件", "Export photo to Files")
                                  : l.text("导出选区到文件", "Export crop to Files"), systemImage: "square.and.arrow.up")
                        }
                    }
                    Button {
                        if let url = engine.visual { site = Site(url: url) }
                    } label: {
                        Label(engine == .google ? "Google Images / Lens" : "Bing Visual Search", systemImage: "camera.viewfinder")
                    }
                } header: {
                    Text(l.text("按图搜索", "Search by image"))
                } footer: {
                    Text(l.text("打开搜索页，点相机图标，选择相册照片或已导出的选区。结果在网页内显示。若页面没有相机图标，可用 Bing 或 Google App。",
                                "Open the search page, tap its camera icon, and select a photo or exported crop. Results open on the provider’s page. If its camera control is missing, try Bing or the Google app."))
                }
            }
            .navigationTitle(l.text("网页搜索", "Web search"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(l.text("完成", "Done")) { dismiss() } } }
            .onAppear { if editable.isEmpty { editable = query } }
            .sheet(item: $site) { BrowserPage(url: $0.url).ignoresSafeArea() }
            .fileExporter(isPresented: $saveFile, document: photo.map(CropFile.init), contentType: .jpeg, defaultFilename: "StyleLens-\(region.rawValue)") { result in
                if case .failure = result { exportError = true }
            }
            .alert(l.text("导出未完成", "Export failed"), isPresented: $exportError) {
                Button(l.text("好", "OK"), role: .cancel) {}
            }
        }
    }

    private struct Site: Identifiable {
        let url: URL
        var id: URL { url }
    }
}

private struct BrowserPage: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

struct SavedView: View {
    let l: Language
    let entries: [Bookmark]
    let add: (Source, String) -> Void
    let remove: (Set<UUID>) -> Void
    @State private var editing = false
    @State private var url = ""
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Group {
                if entries.isEmpty {
                    ContentUnavailableView(l.text("暂无已保存的来源", "No saved sources"),
                                           systemImage: "bookmark",
                                           description: Text(l.text("收藏分析结果的链接，或添加你在网页上找到的来源。",
                                                                    "Bookmark a result or add a source you found on the web.")))
                } else {
                    List {
                        ForEach(entries) { entry in
                            if let url = entry.source.link {
                                Link(destination: url) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(entry.source.title.isEmpty ? url.host ?? entry.source.url : entry.source.title)
                                            .font(.headline)
                                        if !entry.note.isEmpty {
                                            Text(entry.note).font(.subheadline).foregroundStyle(.secondary)
                                        }
                                        Text(url.host ?? entry.source.url).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .onDelete { offsets in remove(Set(offsets.map { entries[$0].id })) }
                    }
                }
            }
            .navigationTitle(l.text("已存来源", "Saved sources"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { editing = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel(l.text("添加来源", "Add source"))
                }
            }
            .sheet(isPresented: $editing) {
                NavigationStack {
                    Form {
                        TextField(l.text("HTTPS 来源链接", "HTTPS source link"), text: $url)
                            .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                        TextField(l.text("备注", "Note"), text: $note)
                    }
                    .navigationTitle(l.text("添加来源", "Add source"))
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button(l.text("取消", "Cancel")) { editing = false } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button(l.text("保存", "Save")) {
                                guard let link = safeLink(boundedText(url, 2000)) else { return }
                                add(Source(title: link.host ?? link.absoluteString, url: link.absoluteString), note)
                                url = ""
                                note = ""
                                editing = false
                            }
                            .disabled(safeLink(boundedText(url, 2000)) == nil)
                        }
                    }
                }
            }
        }
    }
}

struct SettingsView: View {
    let l: Language
    @Binding var language: String
    let credentials: Credentials
    let editKeys: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(l.text("界面与说明语言", "Interface and help language"), selection: $language) {
                        ForEach(Language.allCases) { item in Text(item.label).tag(item.rawValue) }
                    }
                }
                Section {
                    Button(action: editKeys) {
                        HStack {
                            Text(l.text("管理 API 凭证", "Manage API credentials"))
                            Spacer()
                            Text(credentials.hasStoredKeys ? l.text("已设置", "Configured") : l.text("可选", "Optional"))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                } footer: {
                    Text(l.text("没有 Key 时，可以用本机选区、文字识别和 Google / Bing 搜索。",
                                "Without a key, use the local crop, text recognition and Google / Bing search."))
                }
                Section {
                    NavigationLink(l.text("使用说明", "How to use")) { HelpView(l: l) }
                    NavigationLink(l.text("隐私与数据", "Privacy and data")) { PrivacyView(l: l) }
                    if let url = URL(string: "mailto:malong_in_shanghai@msn.com") {
                        Link(l.text("邮件联系支持", "Email support"), destination: url)
                    }
                    if let url = publicSupportURL(l, help: true) {
                        Link(l.text("在线支持", "Online support"), destination: url)
                    }
                }
            }
            .navigationTitle(l.text("设置", "Settings"))
        }
    }
}

struct KeysView: View {
    let l: Language
    @Binding var saved: Credentials
    @Environment(\.dismiss) private var dismiss
    @State private var draft = Credentials()
    @State private var provider = ModelProvider.openAI
    @State private var compatible = CompatibleModel()
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(l.text("大模型服务", "Model provider"), selection: $provider) {
                        ForEach(ModelProvider.allCases) { item in Text(item.label(l)).tag(item) }
                    }
                    if provider == .openAI {
                        SecureField("sk-…", text: $draft.openAI)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .accessibilityLabel("OpenAI API Key")
                            .accessibilityIdentifier("openai-api-key")
                    } else {
                        SecureField(l.text("模型 API Key", "Model API key"), text: $compatible.apiKey)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                        TextField(l.text("HTTPS API 地址", "HTTPS API URL"), text: $compatible.baseURL)
                            .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                        TextField(l.text("视觉模型名称", "Vision model name"), text: $compatible.model)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                    }
                } header: {
                    Text(l.text("大模型识别", "Model analysis"))
                } footer: {
                    if provider == .openAI {
                        Text(l.text("保存 Key 后，工作台会优先使用 OpenAI 识别和查找来源。",
                                    "Save a key to use OpenAI for visual analysis and source lookup."))
                    } else {
                        Text(l.text("填写可信服务的 OpenAI 兼容地址和支持图片输入的模型。兼容模式提供视觉线索，来源和价格仍需核对。",
                                    "Enter the URL of a trusted OpenAI-compatible service and a model that accepts images. This mode provides visual clues for you to verify."))
                    }
                }
                Section {
                    TextField("Access Key ID", text: $draft.aws.access)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Secret Access Key", text: $draft.aws.secret)
                    SecureField(l.text("Session Token（临时凭证必填）", "Session Token (required for temporary credentials)"), text: $draft.aws.token)
                    Picker(l.text("区域", "Region"), selection: $draft.aws.region) {
                        ForEach(AWSCredentials.regions, id: \.self) { Text($0).tag($0) }
                    }
                } header: {
                    Text(l.text("AWS · 明星候选", "AWS · Celebrity candidates"))
                } footer: {
                    Text(l.text("凭证需有 RecognizeCelebrities 权限，优先使用权限受限的临时凭证。",
                                "Credentials need RecognizeCelebrities access. Prefer scoped temporary credentials."))
                }
                if let error { Text(error).foregroundStyle(.red) }
                Button(l.text("清除设备上的凭证", "Remove credentials from device"), role: .destructive) {
                    do {
                        try Credentials.remove()
                        saved = Credentials()
                        dismiss()
                    } catch { self.error = ResearchError.keychain.message(l) }
                }
            }
            .onAppear {
                draft = saved
                provider = saved.modelProvider
                compatible = saved.compatibleModel ?? CompatibleModel()
            }
            .navigationTitle(l.text("服务凭证", "Service credentials"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(l.text("取消", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(l.text("保存", "Save"), action: store) }
            }
        }
    }

    private func store() {
        draft.openAI = draft.openAI.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.aws.access = boundedText(draft.aws.access, 128)
        draft.aws.secret = boundedText(draft.aws.secret, 256)
        draft.aws.token = boundedText(draft.aws.token, 8192)
        compatible.apiKey = compatible.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        compatible.baseURL = compatible.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        compatible.model = compatible.model.trimmingCharacters(in: .whitespacesAndNewlines)
        if !draft.openAI.isEmpty && !draft.hasOpenAI {
            error = l.text("请检查 OpenAI API Key 格式。", "Check the OpenAI API key format.")
            return
        }
        if !compatible.apiKey.isEmpty && compatible.connection == nil {
            error = l.text("请填写有效的 HTTPS 接口地址、视觉模型名称和 API Key。",
                           "Enter a valid HTTPS API URL, vision model name and API key.")
            return
        }
        let anyAWS = !(draft.aws.access + draft.aws.secret + draft.aws.token).isEmpty
        if anyAWS && !draft.hasAWS {
            error = l.text("请检查 AWS 凭证。临时凭证必须填写 Session Token。",
                           "Check AWS credentials. Temporary credentials need a Session Token.")
            return
        }
        draft.preferredModel = provider
        draft.compatibleModel = compatible.apiKey.isEmpty ? nil : compatible
        do {
            if draft.hasStoredKeys { try draft.store() }
            else { try Credentials.remove() }
            saved = draft
            dismiss()
        } catch { self.error = ResearchError.keychain.message(l) }
    }
}

struct HelpView: View {
    let l: Language
    var body: some View {
        List {
            Section(l.text("导入并选择区域", "Import and select a region")) {
                Text(l.text("从相册选择照片，选择上装、下装、鞋或配饰。拖动选框与右下角手柄，保留徽标、接缝和鞋底等细节。",
                            "Choose a photo and pick a garment region. Move and resize the box to frame details like logos, seams or the sole."))
                Text(l.text("扫描选区文字可提取衣标、店招或活动字样。留意识别错字。",
                            "Read text in the crop to capture labels, signs or event names. Review the extracted text before searching."))
            }
            Section(l.text("不用 API Key", "Without an API key")) {
                Text(l.text("选择 Google 或 Bing。可用文字搜索，也可导出选区并在搜图页面手动选择该文件。找到来源后可复制链接，回到「来源」添加。",
                            "Choose Google or Bing. Search edited keywords, or export the crop and pick the file on the image-search page. Copy a result link and add it in Sources."))
            }
            Section(l.text("使用 API Key", "With an API key")) {
                Text(l.text("在工作台填写大模型 API Key 后，点「大模型识别」。OpenAI 可以查找来源，兼容接口可返回可见单品的视觉线索。AWS 可提供已收录明星候选。",
                            "Set a model API key in Research, then tap Analyze with model. OpenAI can look up sources, and compatible endpoints return visual clues. AWS can return candidates from its celebrity catalogue."))
                Text(l.text("同款要核对型号或系列与可靠来源。相似款有单独标记，报价保留来源币种。",
                            "Exact matches require a model or collection and supporting sources. Similar items are marked separately, with prices in the source currency."))
            }
        }
        .navigationTitle(l.text("使用说明", "How to use"))
    }
}

struct PrivacyView: View {
    let l: Language
    var body: some View {
        List {
            Section(l.text("设备上的数据", "On-device data")) {
                Text(l.text("照片预览、选区裁切和文字识别在设备上完成。选择的图片和分析结果留在当前会话；凭证仅存于本设备的系统钥匙串，可在设置清除。已存链接可逐条删除。",
                            "Preview, cropping and OCR run on the device. Selected photos and reports stay in the current session. Keys are stored in this device’s Keychain and can be cleared in Settings. Delete saved links in Sources."))
            }
            Section(l.text("第三方搜索", "Third-party search")) {
                Text(l.text("你同意联网分析后，照片和必要线索会发送到你配置的大模型服务或 AWS。提交前会显示接收方。Google / Bing 会接收你在搜索流程中提交的内容，适用各提供商的数据政策。",
                            "With your permission, the configured model provider or AWS receives the photo and relevant clues. Recipients are shown before submission. Google or Bing receive content you submit in their search flow. Each provider’s privacy policies apply."))
            }
            Section(l.text("导出", "Export")) {
                Text(l.text("通过「文件」导出的照片由你管理。移除应用或清除会话不会删除这些独立文件。",
                            "You control any photo exported to Files. Clearing the session or removing the app does not erase separately exported files."))
            }
            if let url = publicSupportURL(l) {
                Link(l.text("在线隐私政策", "Online privacy policy"), destination: url)
            }
        }
        .navigationTitle(l.text("隐私与数据", "Privacy and data"))
    }
}

private func publicSupportURL(_ l: Language, help: Bool = false) -> URL? {
    let section = help ? "support-" : ""
    return URL(string: "https://malonginshanghai.github.io/style-lens-support/#" + section + l.text("zh", "en"))
}
