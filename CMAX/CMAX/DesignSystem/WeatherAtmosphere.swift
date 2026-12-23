import SwiftUI

struct WeatherAtmosphere: View {
    var code: Int?
    var isDay: Bool

    private var colors: [Color] {
        if !isDay { return [Color(rgb: 0x192A61), Color(rgb: 0x101D45), Color(rgb: 0x14244A)] }
        if WeatherCondition.isPrecipitation(code) {
            return [Color(rgb: 0x294C78), Color(rgb: 0x1A315B), Color(rgb: 0x273766)]
        }
        return [Color(rgb: 0x2366A3), Color(rgb: 0x224A83), Color(rgb: 0x253668)]
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(colors: colors, startPoint: .topTrailing, endPoint: .bottomLeading)
                Canvas { context, size in
                    for layer in 0..<5 {
                        let y = size.height * (0.52 + Double(layer) * 0.105)
                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addCurve(to: CGPoint(x: size.width, y: y - 27),
                                      control1: CGPoint(x: size.width * 0.32, y: y + 34),
                                      control2: CGPoint(x: size.width * 0.68, y: y - 51))
                        path.addLine(to: CGPoint(x: size.width, y: size.height))
                        path.addLine(to: CGPoint(x: 0, y: size.height))
                        path.closeSubpath()
                        context.fill(path, with: .color(WeatherStyle.cyan.opacity(0.025 + Double(layer) * 0.009)))
                    }
                    for i in 0..<78 {
                        let x = (sin(Double(i) * 41.17) * 0.5 + 0.5) * size.width
                        let y = (cos(Double(i) * 17.31) * 0.5 + 0.5) * size.height
                        let dot = CGRect(x: x, y: y, width: 1.3, height: 1.3)
                        context.fill(Path(ellipseIn: dot), with: .color(.white.opacity(0.12)))
                    }
                }
                RadialGradient(colors: [WeatherStyle.cyan.opacity(0.25), .clear],
                               center: .topTrailing, startRadius: 0, endRadius: max(proxy.size.width, 230) * 0.8)
            }
        }
        .accessibilityHidden(true)
    }
}

struct AtmosphereArt: View {
    var code: Int?
    var isDay: Bool

    private var cloudy: Bool { (code ?? 0) >= 2 }
    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let orb = width * 0.58
            ZStack {
                Circle().fill(isDay ? Color(rgb: 0xFFD184).opacity(0.28) : Color(rgb: 0x68D7FF).opacity(0.22))
                    .blur(radius: 20).frame(width: width * 0.82, height: width * 0.82)
                ForEach(0..<3) { index in
                    Circle().strokeBorder(.white.opacity(0.12 - Double(index) * 0.025), lineWidth: 1)
                        .frame(width: orb + CGFloat(index + 1) * 13, height: orb + CGFloat(index + 1) * 13)
                }
                if isDay {
                    Circle().fill(LinearGradient(colors: [Color(rgb: 0xFFF4BD), Color(rgb: 0xFFD184), Color(rgb: 0xF39C62)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: orb, height: orb)
                        .shadow(color: WeatherStyle.amber.opacity(0.4), radius: 12)
                } else {
                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: orb * 0.8))
                        .foregroundStyle(LinearGradient(colors: [.white, Color(rgb: 0x68D7FF)], startPoint: .top, endPoint: .bottom))
                }
                if cloudy {
                    Image(systemName: WeatherCondition.isPrecipitation(code) ? "cloud.rain.fill" : "cloud.fill")
                        .font(.system(size: width * 0.58, weight: .medium))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, Color(rgb: 0xA9C8F5))
                        .shadow(color: Color(rgb: 0x0B2147).opacity(0.4), radius: 8, y: 5)
                        .offset(x: -width * 0.04, y: width * 0.25)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityHidden(true)
    }
}

