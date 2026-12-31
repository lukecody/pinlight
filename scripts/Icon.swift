import SwiftUI

@main struct Icon {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let renderer = ImageRenderer(content: AppIcon())
        let output = URL(fileURLWithPath: "build/OfficeLamp.iconset")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for points in [16, 32, 128, 256, 512] {
            for scale in 1...2 {
                renderer.scale = CGFloat(points * scale) / 1024
                guard let image = renderer.cgImage,
                      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                else { exit(1) }
                let file = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
                try png.write(to: output.appendingPathComponent(file))
            }
        }
    }
}
