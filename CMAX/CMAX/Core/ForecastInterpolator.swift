import Foundation

struct ForecastInterpolator {
    func sample(_ points: [WeatherPoint], at date: Date, maxGap: TimeInterval = 7200,
                value: (WeatherPoint) -> Double?) -> Double? {
        let valid = points.compactMap { point in value(point).map { (point.date, $0) } }
        if let exact = valid.first(where: { $0.0 == date }) { return exact.1 }
        guard let left = valid.last(where: { $0.0 < date }),
              let right = valid.first(where: { $0.0 > date }) else { return nil }
        let gap = right.0.timeIntervalSince(left.0)
        guard gap > 0, gap <= maxGap else { return nil }
        let fraction = date.timeIntervalSince(left.0) / gap
        return left.1 + (right.1 - left.1) * fraction
    }
}
