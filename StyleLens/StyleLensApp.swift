import SwiftUI
import PhotosUI
import SafariServices
import UniformTypeIdentifiers

private let paper = Color(light: UIColor(red: 0.97, green: 0.96, blue: 0.94, alpha: 1), dark: UIColor(red: 0.10, green: 0.09, blue: 0.11, alpha: 1))
private let accent = Color(light: UIColor(red: 0.54, green: 0.15, blue: 0.34, alpha: 1), dark: UIColor(red: 1, green: 0.66, blue: 0.81, alpha: 1))
private let softPink = Color(light: UIColor(red: 0.98, green: 0.87, blue: 0.92, alpha: 1), dark: UIColor(red: 0.28, green: 0.15, blue: 0.22, alpha: 1))

extension Color {
    fileprivate init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

@main
struct StyleLensApp: App {
    @AppStorage("language") private var language = Language.initial.rawValue
    @AppStorage("bookmarks") private var storedBookmarks = Data()
    @State private var credentials = Credentials.stored()
    @State private var tab = 0
    @State private var editingKeys = false

    private var l: Language { Language(rawValue: language) ?? .initial }
    private var bookmarks: [Bookmark] { (try? JSONDecoder().decode([Bookmark].self, from: storedBookmarks)) ?? [] }

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                ResearchView(l: l, credentials: credentials, editKeys: { editingKeys = true }, save: add)
                    .tabItem { Label(l.text("研究", "Research"), systemImage: "viewfinder") }.tag(0)
                SavedView(l: l, entries: bookmarks, add: add, remove: remove)
                    .tabItem { Label(l.text("来源", "Sources"), systemImage: "bookmark") }.tag(1)
                SettingsView(l: l, language: $language, credentials: credentials, editKeys: { editingKeys = true })
                    .tabItem { Label(l.text("设置", "Settings"), systemImage: "slider.horizontal.3") }.tag(2)
            }
            .tint(accent)
            .environment(\.locale, Locale(identifier: l.code))
            .sheet(isPresented: $editingKeys) { KeysView(l: l, saved: $credentials) }
        }
    }

    private func add(_ source: Source, _ note: String) {
        guard source.link != nil, !bookmarks.contains(where: { $0.source.url == source.url }) else { return }
        let entries = [Bookmark(source: source, note: boundedText(note, 250))] + bookmarks
        storedBookmarks = (try? JSONEncoder().encode(Array(entries.prefix(100)))) ?? storedBookmarks
    }

    private func remove(_ removed: Set<UUID>) {
        storedBookmarks = (try? JSONEncoder().encode(bookmarks.filter { !removed.contains($0.id) })) ?? storedBookmarks
    }
}

private struct ResearchView: View {
    let l: Language
    let credentials: Credentials
    let editKeys: () -> Void
    var save: (Source, String) -> Void
    @State private var picker: PhotosPickerItem?
    @State private var photo: Data?
    @State private var preview: UIImage?
    @State private var region: Region = .photo
    @State private var box = Region.photo.canvas
    @State private var name = ""
    @State private var clues = ""
    @State private var ocr: [String] = []
    @State private var report: Report?
    @State private var candidates: [Candidate] = []
    @State private var didCheckAWS = false
    @State private var selectError: String?
    @State private var serviceErrors: [String] = []
    @State private var activeTask: Task<Void, Never>?
    @State private var requestID = UUID()
    @State private var consent = false
    @State private var showSearch = false
    @State private var demo = false
    @State private var importing = false

    private var model: ModelConnection? { credentials.activeModel }
    private var result: Report? { demo ? Demo.report(l) : report }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 21) {
                    header
                    modelSettings
                    if let preview {
                        CropPreview(image: preview, crop: $box, editable: region != .photo)
                            .frame(height: 310)
                            .accessibilityLabel(l.text("所选照片", "Selected photo"))
                        regionTools
                        cluesCard
                        actions
                        if let selectError { Text(selectError).foregroundStyle(accent).font(.footnote) }
                        outcome
                    } else {
                        placeholder
                        if let selectError { Text(selectError).foregroundStyle(accent).font(.footnote) }
                    }
                }
                .frame(maxWidth: 680)
                .padding(.horizontal, 19)
                .padding(.top, 10)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
            .background(paper.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Label(l.text("衣眼", "Style Lens"), systemImage: "viewfinder")
                        .labelStyle(.titleAndIcon)
                        .font(.headline.weight(.heavy))
                }
                if photo != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: reset) { Image(systemName: "xmark.circle") }
                            .accessibilityLabel(l.text("清除照片", "Clear photo"))
                    }
                }
            }
            .task(id: picker) { await importPhoto() }
            .onChange(of: box) { _, _ in ocr = [] }
            .confirmationDialog(l.text("同意发送照片？", "Share this photo?"),
                                isPresented: $consent, titleVisibility: .visible) {
                Button(l.text("我有权限分享，继续", "I have permission. Continue.")) { startResearch() }
                Button(l.text("取消", "Cancel"), role: .cancel) {}
            } message: {
                Text(consentText)
            }
            .sheet(isPresented: $showSearch) {
                SearchSheet(l: l, query: query, photo: try? focusedPhoto(), region: region)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(l.text("查人物，\n找穿搭。", "Find the person.\nTrace the outfit."))
                .font(.system(.largeTitle, design: .serif, weight: .heavy))
                .accessibilityAddTraits(.isHeader)
            Text(l.text("从一张照片出发，核对人物、品牌、型号和价格。",
                        "Start with a photo. Check people, brands, models and prices."))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }

    private var photoPicker: some View {
        PhotosPicker(selection: $picker, matching: .images) {
            Label(preview == nil ? l.text("选择照片", "Choose photo") : l.text("更换照片", "Replace photo"),
                  systemImage: "photo.on.rectangle.angled")
                .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("choose-photo")
        .buttonStyle(.borderedProminent)
    }

    private var placeholder: some View {
        VStack(spacing: 13) {
            VStack(spacing: 13) {
                if importing { ProgressView(l.text("正在载入…", "Loading photo…")) }
                photoPicker
            }
            .padding(16)
            .background(.background, in: .rect(cornerRadius: 18))
            Button(action: openDemo) {
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 9) {
                        Label(l.text("使用公开示例", "Use public example"), systemImage: "photo")
                            .font(.headline)
                        Text(l.text("玛格特·罗比的悉尼造型", "Margot Robbie in Sydney"))
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.primary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 15)
                    GeometryReader { proxy in
                        Image("EditorialSample")
                            .resizable()
                            .scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .clipped()
                    }
                    .frame(width: 135)
                    .accessibilityHidden(true)
                }
                .frame(minHeight: 160, maxHeight: 160)
                .background(softPink)
                .clipShape(.rect(cornerRadius: 18))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("use-example")
        }
        .frame(maxWidth: .infinity)
    }

    private var regionTools: some View {
        VStack(alignment: .leading, spacing: 9) {
            ScrollView(.horizontal) {
                HStack(spacing: 7) {
                    ForEach(Region.allCases) { item in
                        Button {
                            region = item
                            box = item.canvas
                        } label: {
                            Label(item.title(l), systemImage: item.icon)
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 12)
                                .frame(minHeight: 44)
                                .background(region == item ? softPink : Color(uiColor: .secondarySystemBackground),
                                            in: .capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(region == item ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            if region != .photo {
                Text(l.text("拖动选框，右下角可缩放。让商标、纽扣或鞋底填满选区。",
                            "Drag to move or resize with the corner handle. Frame the logo, fasteners or sole."))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if demo {
                if let url = URL(string: "https://commons.wikimedia.org/wiki/File:Margot_Robbie_(53012385004).jpg") {
                    Link("Eva Rinaldi · CC BY-SA 2.0", destination: url).font(.footnote)
                }
            }
        }
    }

    private var cluesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(l.text("照片线索", "Photo clues")).font(.headline)
            TextField(l.text("人名（已知时填写）", "Known name (optional)"), text: $name)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
            TextField(l.text("活动、日期、品牌标志或款号", "Event, date, logo or model number"), text: $clues)
                .textFieldStyle(.roundedBorder)
            Button {
                readVisibleText()
            } label: { Label(l.text("扫描选区文字", "Read text in selection"), systemImage: "text.viewfinder") }
                .font(.subheadline.weight(.semibold))
            if !ocr.isEmpty {
                Text(ocr.joined(separator: " · ")).font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .panel()
    }

    private var modelSettings: some View {
        Button(action: editKeys) {
            HStack {
                Label(l.text("大模型 API Key", "Model API key"), systemImage: "key")
                Spacer()
                Text(model?.model ?? l.text("网页搜索", "Web search"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .panel()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("model-key-settings")
    }

    private var actions: some View {
        VStack(spacing: 9) {
            if model != nil {
                Button { consent = true } label: {
                    Label(l.text("大模型识别", "Analyze with model"), systemImage: "sparkle.magnifyingglass")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(activeTask != nil)
                .accessibilityIdentifier("model-analysis")
                webSearchButton.buttonStyle(.bordered)
            } else {
                webSearchButton.buttonStyle(.borderedProminent)
                if credentials.hasAWS {
                    Button { consent = true } label: {
                        Label(l.text("用 AWS 查找明星候选", "Find celebrity candidates with AWS"), systemImage: "person.crop.rectangle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(activeTask != nil)
                }
            }
            if activeTask != nil {
                HStack {
                    ProgressView()
                    Text(l.text("正在识别…", "Analyzing…"))
                    Spacer()
                    Button(l.text("取消", "Cancel"), action: cancelResearch)
                }
                .font(.subheadline)
            }
            photoPicker.buttonStyle(.automatic)
        }
    }

    private var webSearchButton: some View {
        Button {
            showSearch = true
        } label: {
            Label(l.text("Google / Bing 搜索", "Search Google / Bing"), systemImage: "magnifyingglass")
                .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("web-search")
    }

    @ViewBuilder private var outcome: some View {
        if !serviceErrors.isEmpty || didCheckAWS || result != nil {
            VStack(alignment: .leading, spacing: 12) {
                Text(demo ? l.text("公开示例", "Public example") : l.text("核对结果", "Research results"))
                    .font(.title2.bold()).accessibilityAddTraits(.isHeader)
                ForEach(Array(serviceErrors.enumerated()), id: \.offset) { _, error in
                    Text(error).font(.footnote).foregroundStyle(accent)
                }
                if didCheckAWS {
                    VStack(alignment: .leading, spacing: 9) {
                        Text(l.text("AWS 明星候选", "AWS celebrity candidates")).font(.headline)
                        if candidates.isEmpty {
                            Text(l.text("未达到匹配门槛。可按活动或服装反向查图。",
                                        "No candidate reached the match threshold. Try a reverse image search by event or outfit."))
                                .foregroundStyle(.secondary)
                        }
                        ForEach(Array(candidates.enumerated()), id: \.offset) { _, person in
                            Text("\(person.name) · \(Int(person.confidence.rounded()))%").font(.subheadline.bold())
                            Links(l: l, sources: person.sources, note: person.name, save: save)
                            Button(l.text("用候选姓名查穿搭", "Search this name and outfit")) {
                                name = person.name
                                showSearch = true
                            }
                            .font(.footnote.weight(.semibold))
                        }
                        if !candidates.isEmpty {
                            Text(l.text("候选来自 AWS，可用原图或公开报道交叉确认。", "These are AWS candidates. Cross-check against the original photo or reporting."))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .panel()
                }
                if let result {
                    if let profile = result.profile {
                        VStack(alignment: .leading, spacing: 7) {
                            Text(profile.name).font(.headline)
                            Text(profile.summary)
                            Text(profile.evidence).foregroundStyle(.secondary).font(.subheadline)
                            Links(l: l, sources: profile.sources, note: profile.name, save: save)
                        }
                        .panel()
                    } else if !didCheckAWS {
                        Text(l.text("暂未核对到人物。试试用活动线索搜索原图。",
                                    "Person unverified. Try searching for the original with event clues."))
                            .foregroundStyle(.secondary).font(.subheadline)
                    }
                    ForEach(Array(result.items.enumerated()), id: \.offset) { _, item in
                        GarmentCard(l: l, item: item, save: save)
                    }
                    if result.items.isEmpty {
                        Text(l.text("没有可展示的单品。试试裁出商标或鞋型。",
                                    "No items to show. Try cropping around a logo or the shoe shape."))
                            .foregroundStyle(.secondary).font(.subheadline)
                    }
                }
            }
        }
    }

    private var query: String {
        let terms = [boundedText(name, 80), boundedText(clues, 180)] + Array(ocr.prefix(4)) + [region.searchTerm]
        return boundedText(terms.filter { !$0.isEmpty }.joined(separator: " "), 250)
    }

    private var consentText: String {
        var recipients: [String] = []
        if let model {
            recipients.append(l.text("将向 " + model.destination + " 发送照片、选区和文字线索。",
                                     "The photo, crop and clues will be sent to " + model.destination + "."))
        }
        if credentials.hasAWS {
            recipients.append(l.text("AWS Rekognition 将收到整图，用于搜索明星候选。",
                                     "AWS Rekognition receives the photo for celebrity search."))
        }
        return recipients.joined(separator: " ")
    }

    private func focusedPhoto() throws -> Data {
        guard let photo else { throw ResearchError.invalidPhoto }
        return region == .photo ? photo : try PhotoTools.crop(photo, to: box)
    }

    private func importPhoto() async {
        guard let picker else { return }
        importing = true
        defer { if !Task.isCancelled { importing = false } }
        do {
            guard let picked = try await picker.loadTransferable(type: Data.self), !Task.isCancelled else { return }
            let normalized = try await Task.detached(priority: .userInitiated) { try PhotoTools.normalize(picked) }.value
            guard !Task.isCancelled, let converted = UIImage(data: normalized) else { return }
            install(photo: normalized, preview: converted, example: false)
        } catch {
            if !Task.isCancelled { selectError = ResearchError.invalidPhoto.message(l) }
        }
    }

    private func openDemo() {
        guard let image = UIImage(named: "EditorialSample"),
              let jpeg = image.jpegData(compressionQuality: 0.9) else { return }
        install(photo: jpeg, preview: image, example: true)
    }

    private func install(photo: Data, preview: UIImage, example: Bool) {
        reset(clearPicker: false)
        self.photo = photo
        self.preview = preview
        demo = example
        if example {
            name = "Margot Robbie"
            clues = "Barbie Westfield Sydney June 2023"
        }
    }

    private func reset() { reset(clearPicker: true) }

    private func reset(clearPicker: Bool) {
        cancelResearch()
        if clearPicker { picker = nil }
        photo = nil
        preview = nil
        region = .photo
        box = region.canvas
        name = ""
        clues = ""
        ocr = []
        report = nil
        candidates = []
        didCheckAWS = false
        demo = false
        importing = false
        selectError = nil
        serviceErrors = []
    }

    private func readVisibleText() {
        guard let data = try? focusedPhoto() else { return }
        let reference = photo
        let referenceBox = box
        let referenceRegion = region
        Task {
            let text = await PhotoTools.readText(in: data)
            guard photo == reference, box == referenceBox, region == referenceRegion else { return }
            ocr = text
            selectError = text.isEmpty
                ? l.text("这一选区未读到清晰文字。", "No readable text was found in this selection.")
                : nil
        }
    }

    private func cancelResearch() {
        requestID = UUID()
        activeTask?.cancel()
        activeTask = nil
    }

    private func startResearch() {
        guard activeTask == nil, let photo else { return }
        let token = UUID()
        let focus = region == .photo ? nil : try? focusedPhoto()
        let settings = credentials
        let model = settings.activeModel
        guard model != nil || settings.hasAWS else { return }
        let input = ResearchInput(photo: photo, focus: focus, region: region, name: boundedText(name, 90),
                                  clues: boundedText(clues, 200), text: ocr, language: l.code)
        requestID = token
        report = nil
        candidates = []
        didCheckAWS = false
        serviceErrors = []
        demo = false
        activeTask = Task {
            async let outfit = modelReport(input: input, model: model)
            async let celebrity: Result<[Candidate], Error>? = settings.hasAWS ? captured { try await CelebritySearch.lookup(photo: photo, key: settings.aws) } : nil
            let (clothing, person) = await (outfit, celebrity)
            guard !Task.isCancelled, requestID == token else { return }
            if let clothing {
                switch clothing {
                case .success(let value): report = value
                case .failure(let error): serviceErrors.append((model?.destination ?? "") + " · " + (error as? ResearchError ?? .unavailable).message(l))
                }
            }
            if let person {
                switch person {
                case .success(let value): candidates = value; didCheckAWS = true
                case .failure(let error): serviceErrors.append("AWS · " + (error as? ResearchError ?? .unavailable).message(l))
                }
            }
            activeTask = nil
        }
    }
}

private func modelReport(input: ResearchInput, model: ModelConnection?) async -> Result<Report, Error>? {
    guard let model else { return nil }
    return await captured { try await OutfitResearch.lookup(input: input, connection: model) }
}

private func captured<T>(_ operation: () async throws -> T) async -> Result<T, Error> {
    do { return .success(try await operation()) }
    catch { return .failure(error) }
}

private struct GarmentCard: View {
    let l: Language
    let item: Garment
    let save: (Source, String) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .top) {
                Label(item.region.title(l), systemImage: item.region.icon).font(.footnote.weight(.semibold)).foregroundStyle(accent)
                Spacer()
                Text(item.match.label(l)).font(.caption.weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(softPink, in: .capsule)
            }
            Text(item.name).font(.headline)
            let line = [item.brand, item.model].filter { !$0.isEmpty }.joined(separator: " · ")
            if !line.isEmpty { Text(line).font(.subheadline.weight(.semibold)) }
            if !item.evidence.isEmpty { Text(item.evidence).font(.subheadline).foregroundStyle(.secondary) }
            if let price = item.price {
                Text(price.description(l)).font(.subheadline.bold())
                Links(l: l, sources: [price.source], note: item.name, save: save)
            } else {
                Text(l.text("暂无可核实报价", "No verifiable price")).font(.footnote).foregroundStyle(.secondary)
            }
            Links(l: l, sources: item.sources.filter { $0.url != item.price?.source.url }, note: item.name, save: save)
        }
        .panel()
    }
}

private struct Links: View {
    let l: Language
    let sources: [Source]
    let note: String
    let save: (Source, String) -> Void
    @State private var saved: Set<String> = []

    var body: some View {
        ForEach(Array(sources.enumerated()), id: \.offset) { _, source in
            if let url = source.link {
                HStack {
                    Link(destination: url) {
                        Label(source.title.isEmpty ? url.host ?? l.text("打开来源", "Open source") : source.title, systemImage: "link")
                    }
                    Spacer()
                    Button {
                        save(source, note)
                        saved.insert(source.url)
                    } label: {
                        Image(systemName: saved.contains(source.url) ? "bookmark.fill" : "bookmark")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(l.text("保存来源", "Save source"))
                }
                .font(.subheadline)
            }
        }
    }
}

extension View {
    fileprivate func panel() -> some View {
        padding(15).frame(maxWidth: .infinity, alignment: .leading)
            .background(.background, in: .rect(cornerRadius: 16))
    }
}
