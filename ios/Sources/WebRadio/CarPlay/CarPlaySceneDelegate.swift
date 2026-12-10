import CarPlay
import Observation
import UIKit

/// The CarPlay interface: a list of stations, and the system Now Playing screen.
/// Referenced from Info.plist (CPTemplateApplicationSceneSessionRoleApplication).
@MainActor
@objc(CarPlaySceneDelegate)
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var interfaceController: CPInterfaceController?
    private var listTemplate: CPListTemplate?

    private var store: StationStore { .shared }
    private var player: RadioPlayer { .shared }

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        self.interfaceController = interfaceController

        let list = CPListTemplate(title: "Stations", sections: [])
        list.emptyViewTitleVariants = ["No stations"]
        listTemplate = list

        interfaceController.setRootTemplate(list, animated: false, completion: nil)
        trackChanges()
    }

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
        self.interfaceController = nil
        listTemplate = nil
    }

    /// Rebuilds the list now, and again whenever the stations or the playback state change.
    private func trackChanges() {
        withObservationTracking {
            rebuildList()
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.interfaceController != nil else { return }
                self.trackChanges()
            }
        }
    }

    private func rebuildList() {
        let stations = store.stations
        let currentID = player.current?.id
        let isPlaying = player.isPlaying

        let builtIn = stations.filter { !$0.isCustom }.map { item(for: $0, currentID: currentID, isPlaying: isPlaying) }
        let custom = stations.filter(\.isCustom).map { item(for: $0, currentID: currentID, isPlaying: isPlaying) }

        var sections = [CPListSection(items: builtIn)]
        if !custom.isEmpty {
            sections.append(CPListSection(items: custom, header: "My stations", sectionIndexTitle: nil))
        }
        listTemplate?.updateSections(sections)
    }

    private func item(for station: Station, currentID: String?, isPlaying: Bool) -> CPListItem {
        let item = CPListItem(
            text: station.name,
            detailText: station.subtitle,
            image: UIImage(systemName: "dot.radiowaves.left.and.right")
        )
        item.isPlaying = station.id == currentID && isPlaying
        item.playingIndicatorLocation = .trailing
        item.handler = { [weak self] _, completion in
            self?.select(station)
            completion()
        }
        return item
    }

    private func select(_ station: Station) {
        if player.current?.id != station.id || !player.isPlaying {
            player.play(station)
        }
        guard let interfaceController, !(interfaceController.topTemplate is CPNowPlayingTemplate) else { return }
        interfaceController.pushTemplate(CPNowPlayingTemplate.shared, animated: true, completion: nil)
    }
}
