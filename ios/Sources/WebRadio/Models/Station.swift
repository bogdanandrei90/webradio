import Foundation

struct Station: Identifiable, Hashable, Codable {
    var name: String
    var url: URL
    var country: String = ""
    var flag: String = ""
    var genre: String = ""
    var tagline: String = ""
    var isCustom: Bool = false

    var id: String { url.absoluteString }

    /// Short line shown under the station name.
    var subtitle: String {
        if !tagline.isEmpty { return tagline }
        return [country, genre].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var countryLabel: String {
        [flag, country].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

extension Station {
    /// The presets shipped with the web app (radio.html).
    static let builtIn: [Station] = [
        .preset("MegaStar FM", "https://megastar-cope.flumotion.com/playlist.m3u8", "Spain", "🇪🇸", "Pop", "Spain pop hits"),
        .preset("m2o FM", "https://streamcdnh17-4c4b867c89244861ac216426883d1ad0.msvdn.net/radiom2o/radiom2o/play1.m3u8", "Italy", "🇮🇹", "Dance", "Italy Dance"),
        .preset("Dance FM", "https://edge126.rcs-rds.ro/profm/dancefm.mp3", "Romania", "🇷🇴", "Electronic", "Club and electronic"),
        .preset("Off Radio", "https://s7.yesstreaming.net/stream/8000", "Greece", "🇬🇷", "Lounge", "Smooth lounge"),
        .preset("Capital FM", "https://media-ssl.musicradio.com/Capital", "UK", "🇬🇧", "Chart", "UK chart radio"),
        .preset("Vanilla Smooth Radio", "https://smooth.vanillaradio.com:8032/live", "Greece", "🇬🇷", "Smooth", "Smooth radio"),
        .preset("Vanilla Deep Radio", "https://stream.vanillaradio.com:8016/stream/stream", "Greece", "🇬🇷", "Deep House", "Deep house"),
        .preset("ManCode Radio", "https://stream.radiojar.com/2kqw1800x68uv", "Greece", "🇬🇷", "Variety", "Variety"),
        .preset("Europa FM", "https://astreaming.edi.ro:8443/EuropaFM_aac", "Romania", "🇷🇴", "Mainstream", "Mainstream mix"),
        .preset("MC2", "https://n23-eu.rcs.revma.com/txdn8d324ucwv", "Italy", "🇮🇹", "Variety", "International variety"),
        .preset("Antenne Bayern", "https://s1-webradio.antenne.de/antenne/stream/aacp", "Germany", "🇩🇪", "Variety", "German variety"),
    ]

    private static func preset(
        _ name: String, _ url: String, _ country: String, _ flag: String, _ genre: String, _ tagline: String
    ) -> Station {
        Station(name: name, url: URL(string: url)!, country: country, flag: flag, genre: genre, tagline: tagline)
    }
}
