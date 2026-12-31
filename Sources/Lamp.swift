import SwiftUI

/// The three registered LIANTRAL renders from Luke's Office Lamp case study.
struct Lamp: View {
    let tint: Color
    var intensity: Double = 1
    var cool: Double = 0
    var coloured = false

    static let off = load("off")
    static let warm = load("lit")
    static let daylight = load("cool")

    private static func load(_ state: String) -> NSImage {
        guard let file = Bundle.main.url(forResource: "lamp-" + state, withExtension: "webp"),
              let image = NSImage(contentsOf: file) else {
            return NSImage(systemSymbolName: "lamp.table.fill", accessibilityDescription: nil) ?? NSImage()
        }
        return image
    }

    var body: some View {
        let amount = min(1, 1.15 * sqrt(max(0, intensity)))
        ZStack {
            GeometryReader { size in
                Ellipse().fill(.black.opacity(0.5))
                    .frame(width: size.size.width * 0.61, height: size.size.height * 0.045)
                    .blur(radius: size.size.width * 0.035)
                    .position(x: size.size.width / 2, y: size.size.height * 0.964)
            }
            Image(nsImage: Self.off).resizable()
            ZStack {
                Image(nsImage: Self.warm).resizable()
                    .saturation(2.5).brightness(0.13)
                Image(nsImage: Self.daylight).resizable()
                    .saturation(1.6).brightness(0.1).opacity(coloured ? 1 : cool)
                if coloured {
                    LinearGradient(colors: [tint.opacity(0.82), tint.opacity(0.53)],
                                   startPoint: .top, endPoint: .bottom)
                        .mask(Image(nsImage: Self.daylight).resizable())
                        .mask(GeometryReader { size in
                            Rectangle().frame(height: size.size.height * 0.46)
                        })
                        .blendMode(.multiply)
                }
            }.compositingGroup().opacity(amount)
        }
        .drawingGroup()
        .aspectRatio(5.0 / 9, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

struct AppIcon: View {
    var body: some View {
        let frame = RoundedRectangle(cornerRadius: 185, style: .continuous)
        ZStack {
            frame.fill(RadialGradient(colors: [Color(red: 1, green: 0.83, blue: 0.53),
                                              Color(red: 0.47, green: 0.28, blue: 0.118),
                                              Color(white: 0.065)],
                                      center: UnitPoint(x: 0.5, y: 0.3), startRadius: 70, endRadius: 626))
                .overlay(frame.strokeBorder(.white.opacity(0.26), lineWidth: 6))
                .frame(width: 824, height: 824).shadow(color: .black.opacity(0.3), radius: 16, y: 14)
            Lamp(tint: .orange).frame(height: 748)
        }.frame(width: 1024, height: 1024)
    }
}
