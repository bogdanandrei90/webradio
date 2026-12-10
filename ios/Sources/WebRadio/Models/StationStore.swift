import Foundation
import Observation

/// Built-in presets plus the stations the user added (saved in UserDefaults).
/// Shared by the phone UI and the CarPlay scene.
@MainActor
@Observable
final class StationStore {
    static let shared = StationStore()

    private(set) var custom: [Station]

    var stations: [Station] { Station.builtIn + custom }

    private static let defaultsKey = "radioPlayer.customPresets"

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.defaultsKey),
           let saved = try? JSONDecoder().decode([Station].self, from: data) {
            custom = saved
        } else {
            custom = []
        }
    }

    enum AddError: LocalizedError {
        case missingName, invalidURL, duplicateName, duplicateURL

        var errorDescription: String? {
            switch self {
            case .missingName: "Please enter a station name."
            case .invalidURL: "Please enter a valid stream URL starting with http:// or https://"
            case .duplicateName: "A preset with this name already exists."
            case .duplicateURL: "This stream URL is already in your presets."
            }
        }
    }

    @discardableResult
    func add(name: String, url: String, country: String, genre: String) throws -> Station {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let urlText = url.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !name.isEmpty else { throw AddError.missingName }
        guard let parsed = URL(string: urlText),
              let scheme = parsed.scheme?.lowercased(), ["http", "https"].contains(scheme),
              parsed.host?.isEmpty == false
        else { throw AddError.invalidURL }
        guard !stations.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            throw AddError.duplicateName
        }
        guard !stations.contains(where: { $0.url == parsed }) else { throw AddError.duplicateURL }

        let station = Station(
            name: name,
            url: parsed,
            country: country.trimmingCharacters(in: .whitespacesAndNewlines),
            genre: genre.trimmingCharacters(in: .whitespacesAndNewlines),
            isCustom: true
        )
        custom.append(station)
        save()
        return station
    }

    func delete(_ station: Station) {
        guard station.isCustom else { return }
        custom.removeAll { $0.id == station.id }
        save()
        if RadioPlayer.shared.current?.id == station.id {
            RadioPlayer.shared.stop()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(custom) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }
}
