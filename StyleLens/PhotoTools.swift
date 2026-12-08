import SwiftUI
import UIKit
import UniformTypeIdentifiers
import ImageIO
import Vision

enum PhotoTools {
    static func normalize(_ data: Data, size: Int = 2048) throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let rendered = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: size
              ] as CFDictionary),
              let jpeg = UIImage(cgImage: rendered).jpegData(compressionQuality: 0.86) else {
            throw ResearchError.invalidPhoto
        }
        return jpeg
    }

    static func crop(_ data: Data, to fraction: CGRect) throws -> Data {
        guard let image = UIImage(data: data)?.cgImage else { throw ResearchError.invalidPhoto }
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        let rect = CGRect(x: fraction.minX * width, y: fraction.minY * height,
                          width: fraction.width * width, height: fraction.height * height)
        guard let part = image.cropping(to: rect.integral.intersection(CGRect(x: 0, y: 0, width: width, height: height))),
              let jpeg = UIImage(cgImage: part).jpegData(compressionQuality: 0.9) else {
            throw ResearchError.invalidPhoto
        }
        return jpeg
    }

    static func readText(in data: Data) async -> [String] {
        await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["en-US", "zh-Hans"]
            request.usesLanguageCorrection = false
            let handler = VNImageRequestHandler(data: data, orientation: .up)
            guard (try? handler.perform([request])) != nil else { return [] }
            let candidates = (request.results ?? []).compactMap { entry -> String? in
                guard let result = entry.topCandidates(1).first, result.confidence >= 0.42 else { return nil }
                let text = boundedText(result.string, 40)
                return text.count >= 2 ? text : nil
            }
            var seen = Set<String>()
            return Array(candidates.filter { seen.insert($0.lowercased()).inserted }.prefix(10))
        }.value
    }
}

struct CropPreview: View {
    let image: UIImage
    @Binding var crop: CGRect
    let editable: Bool
    @State private var initial: CGRect?

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let scale = min(size.width / image.size.width, size.height / image.size.height)
            let w = image.size.width * scale
            let h = image.size.height * scale
            let x = (size.width - w) / 2
            let y = (size.height - h) / 2
            let rect = CGRect(x: x + crop.minX * w, y: y + crop.minY * h, width: crop.width * w, height: crop.height * h)
            ZStack(alignment: .topLeading) {
                Color.black.opacity(0.93)
                Image(uiImage: image)
                    .resizable()
                    .frame(width: w, height: h)
                    .position(x: size.width / 2, y: size.height / 2)
                if editable {
                    Path { path in
                        path.addRect(CGRect(x: x, y: y, width: w, height: h))
                        path.addRect(rect)
                    }
                    .fill(.black.opacity(0.45), style: FillStyle(eoFill: true))
                    .allowsHitTesting(false)
                    Rectangle().strokeBorder(.white, lineWidth: 1.5)
                        .frame(width: rect.width, height: rect.height)
                        .contentShape(Rectangle())
                        .position(x: rect.midX, y: rect.midY)
                        .gesture(drag(w: w, h: h, resizing: false))
                        .accessibilityHidden(true)
                    ZStack {
                        Circle().fill(.white).frame(width: 17, height: 17)
                        Circle().strokeBorder(.black.opacity(0.7), lineWidth: 1).frame(width: 17, height: 17)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .position(x: rect.maxX, y: rect.maxY)
                    .gesture(drag(w: w, h: h, resizing: true))
                    .accessibilityHidden(true)
                }
            }
        }
        .clipShape(.rect(cornerRadius: 21))
    }

    private func drag(w: CGFloat, h: CGFloat, resizing: Bool) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { event in
                let start = initial ?? crop
                initial = start
                let dx = event.translation.width / w
                let dy = event.translation.height / h
                if resizing {
                    crop = CGRect(x: start.minX, y: start.minY,
                                  width: min(max(start.width + dx, 0.12), 1 - start.minX),
                                  height: min(max(start.height + dy, 0.12), 1 - start.minY))
                } else {
                    crop = CGRect(x: min(max(start.minX + dx, 0), 1 - start.width),
                                  y: min(max(start.minY + dy, 0), 1 - start.height),
                                  width: start.width, height: start.height)
                }
            }
            .onEnded { _ in initial = nil }
    }
}

struct CropFile: FileDocument {
    static var readableContentTypes: [UTType] { [.jpeg] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw ResearchError.invalidPhoto }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
