import SwiftUI
import UIKit

extension Color {
    init(rgb: UInt32) {
        self.init(red: Double((rgb >> 16) & 255) / 255,
                  green: Double((rgb >> 8) & 255) / 255,
                  blue: Double(rgb & 255) / 255)
    }
}

enum WeatherStyle {
    private static func adaptive(dark: UInt32, light: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((rgb >> 16) & 255) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }

    static let cyan = adaptive(dark: 0x68D7FF, light: 0x00648B)
    static let blue = Color(rgb: 0x477BFF)
    static let indigo = adaptive(dark: 0x7977F5, light: 0x5147B0)
    static let amber = adaptive(dark: 0xFFD184, light: 0x80500B)
    static let mint = Color(rgb: 0x6DE4C6)
    static let night = Color(rgb: 0x080F25)
    static let card = Color(rgb: 0x152447)
}

struct WeatherBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if scheme == .dark {
                    LinearGradient(colors: [Color(rgb: 0x132650), WeatherStyle.night, Color(rgb: 0x10162F)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading)
                    Ellipse().fill(WeatherStyle.blue.opacity(0.22))
                        .frame(width: proxy.size.width * 0.9, height: 300)
                        .blur(radius: 85).offset(x: proxy.size.width * 0.42, y: -proxy.size.height * 0.35)
                    Ellipse().fill(WeatherStyle.indigo.opacity(0.12))
                        .frame(width: proxy.size.width, height: 250)
                        .blur(radius: 100).offset(x: -proxy.size.width * 0.45, y: proxy.size.height * 0.12)
                } else {
                    LinearGradient(colors: [Color(rgb: 0xDCEAFF), Color(rgb: 0xF3F6FF), Color(rgb: 0xE3ECFF)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct GlassSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var radius: CGFloat = 23

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                ZStack {
                    if #available(iOS 26.0, *) {
                        #if compiler(>=6.2)
                        Color.clear.glassEffect(.regular, in: shape)
                        #else
                        shape.fill(.ultraThinMaterial)
                        #endif
                    } else {
                        shape.fill(.ultraThinMaterial)
                    }
                    shape.fill(scheme == .dark ? WeatherStyle.card.opacity(0.56) : Color.white.opacity(0.38))
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(colors: [Color.white.opacity(scheme == .dark ? 0.26 : 0.9),
                                            Color.white.opacity(0.04), WeatherStyle.blue.opacity(0.20)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1
                ).allowsHitTesting(false)
            }
    }
}

extension View {
    func glassSurface(radius: CGFloat = 23) -> some View {
        modifier(GlassSurface(radius: radius))
    }
}

struct BrandMark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(colors: [WeatherStyle.cyan, WeatherStyle.blue, WeatherStyle.indigo],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            Image(systemName: "cloud.sun.fill")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Color(rgb: 0x10234D))
        }
        .frame(width: 37, height: 37)
        .accessibilityHidden(true)
    }
}

struct SectionHeading: View {
    var title: String
    var detail: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title2.weight(.semibold))
            Spacer(minLength: 8)
            if let detail {
                Text(detail).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            }
        }
        .accessibilityAddTraits(.isHeader)
    }
}

struct EmptyPanel: View {
    var symbol: String
    var title: String
    var message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 13) {
            Image(systemName: symbol).font(.system(size: 32)).foregroundStyle(WeatherStyle.cyan)
                .accessibilityHidden(true)
            Text(title).font(.title3.weight(.semibold))
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action).buttonStyle(.borderedProminent).tint(WeatherStyle.blue)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .glassSurface()
    }
}

struct WeatherFormat {
    var preferences: UserPreferences

    func temperature(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        let converted = preferences.temperatureUnit == .fahrenheit ? value * 9 / 5 + 32 : value
        return "\(Int(converted.rounded()))°"
    }

    var temperatureSuffix: String { preferences.temperatureUnit == .fahrenheit ? "F" : "C" }

    func wind(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        let converted: Double
        switch preferences.windUnit {
        case .kmh: converted = value
        case .mph: converted = value / 1.609344
        case .ms: converted = value / 3.6
        case .knots: converted = value / 1.852
        }
        return "\(Int(converted.rounded())) \(preferences.windUnit.rawValue)"
    }

    func percent(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        return "\(Int(value.rounded()))%"
    }

    func number(_ value: Double?, unit: String, decimals: Int = 0) -> String {
        guard let value, value.isFinite else { return "—" }
        return String(format: "%.*f %@", decimals, value, unit).trimmingCharacters(in: .whitespaces)
    }

    static func direction(_ degrees: Double?) -> String {
        guard let degrees, degrees.isFinite else { return "—" }
        let points = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        let index = Int((degrees / 22.5).rounded())
        return points[((index % 16) + 16) % 16]
    }

    static func date(_ date: Date, zone: TimeZone, template: String) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = zone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }
}

