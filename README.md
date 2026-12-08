# 衣眼 · Style Lens

衣眼是一款 SwiftUI iPhone 工具。你可以从照片中裁出商标、鞋型或配饰，在设备上读取文字，并用 Google 或 Bing 搜索线索。支持简体中文和英文。

Style Lens is a SwiftUI iPhone app for researching outfits. Crop an item or label, read visible text on-device, and follow the clues with Google or Bing. The app supports English and Simplified Chinese.

[免费下载源码 · Download source ZIP](https://github.com/malonginshanghai/style-lens-ios/archive/refs/heads/main.zip) · [隐私政策与支持 · Privacy & support](https://malonginshanghai.github.io/style-lens-support/)

<img src="docs/workspace-zh.jpg" alt="衣眼的中文选区界面" width="285"> <img src="docs/workspace-en.jpg" alt="Style Lens in English" width="285">

## 在 Mac 上运行

1. 下载并解压源码，或克隆本仓库。在安装了 Xcode 的 Mac 上打开 `StyleLens.xcodeproj`。
2. 选择共享的 **StyleLens** scheme 和 iPhone 模拟器，点 **Run**。工程最低要求 iOS 17。
3. 在 App 里选择自己的照片，或点「使用公开示例」。点「扫描选区文字」后，可直接使用 Google / Bing 搜索。
4. 如需在自己的 iPhone 上运行，在 Xcode 登录免费的 Apple 账号，将 **Signing & Capabilities** 的 Team 设为 **Personal Team**，并在需要时改用自己的唯一 Bundle Identifier。免费签名到期后可重新构建安装。[Apple 个人签名说明](https://developer.apple.com/help/account/basics/about-your-developer-account/)

## Run it on your Mac

1. Download and unzip the source, or clone the repository. Open `StyleLens.xcodeproj` on a Mac with Xcode.
2. Select the shared **StyleLens** scheme and an iPhone simulator, then press **Run**. The deployment target is iOS 17.
3. Pick a photo or open the public example. Use **Read text in selection** and follow the clues in **Search Google / Bing**.
4. To run it on your own iPhone, sign in with a free Apple Account in Xcode. Choose **Personal Team** under **Signing & Capabilities** and set a unique bundle identifier if Xcode asks. Free provisioning expires periodically and can be renewed by rebuilding and reinstalling. [Apple's Personal Team guidance](https://developer.apple.com/help/account/basics/about-your-developer-account/)

## 功能说明 · Features

- **无需 API Key · No key required**　裁切图片、扫描文字、搜索关键词及使用搜索引擎的搜图页面。Crop and scan photos, search keywords, or open reverse-image search.
- **可选联网分析 · Optional online analysis**　使用自己的 OpenAI 或 AWS 凭证查询公开穿搭报道和明星候选。使用前确认数据接收方，服务商可能按用量收费。Use your own OpenAI or AWS credentials for outfit research and public celebrity candidates. Confirm the recipients before sharing a photo. Provider usage charges may apply.
- **核对资料 · Review evidence**　有来源的结果会附上链接，显示匹配类型及来源币种。See source links, match labels and prices in the original currency where available.

## 学习入口 · Code guide

- [StyleLensApp.swift](StyleLens/StyleLensApp.swift) — SwiftUI 工作台、分析与结果 · SwiftUI workspace, research and results
- [PhotoTools.swift](StyleLens/PhotoTools.swift) — 裁切和设备端 Vision 文字识别 · Photo crops and on-device Vision OCR
- [CompanionViews.swift](StyleLens/CompanionViews.swift) — Google / Bing 搜索、界面设置与帮助 · Google / Bing search, settings and help
- [Research.swift](StyleLens/Research.swift) 与 [Credentials.swift](StyleLens/Credentials.swift) — 可选服务及凭证处理 · Optional providers and credentials

## 授权与素材 · License and credits

代码可免费下载、用于个人使用与学习，并可本地修改用于学习，详见 [LICENSE](LICENSE)。The project is free to download, build, use personally and study. Local modifications for learning are permitted under [LICENSE](LICENSE).

示例照片为 Eva Rinaldi 的 [Margot Robbie (53012385004).jpg](https://commons.wikimedia.org/wiki/File:Margot_Robbie_(53012385004).jpg)，按 [CC BY-SA 2.0](https://creativecommons.org/licenses/by-sa/2.0/) 许可使用。截图中可能展示经缩放或裁切的照片。The example photo by Eva Rinaldi is licensed under [CC BY-SA 2.0](https://creativecommons.org/licenses/by-sa/2.0/), including the photo as resized or cropped in previews.
