import Foundation

enum DataError: LocalizedError {
    case invalidURL
    case invalidResponse
    case status(Int)
    case missingData

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "The data request could not be created."
        case .invalidResponse: return "The provider returned an unexpected response."
        case .status(let code): return "The provider returned HTTP \(code). Please try again."
        case .missingData: return "The provider did not return usable data."
        }
    }
}

enum HTTPClient {
    static func data(from url: URL, headers: [String: String] = [:]) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        let (data, response) = try await URLSession.shared.data(for: request)
        try Task.checkCancellation()
        guard let response = response as? HTTPURLResponse else { throw DataError.invalidResponse }
        guard (200..<300).contains(response.statusCode) else { throw DataError.status(response.statusCode) }
        return data
    }
}

