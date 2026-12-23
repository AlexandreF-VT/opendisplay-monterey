import AppKit
import Combine
import SwiftUI

/// The menu bar icon and its panel, for macOS 12 where SwiftUI has no
/// MenuBarExtra. Shown only in the menu bar presentation.
@MainActor
final class StatusItemController: NSObject {
    private let controller: SenderController
    private let popover = NSPopover()
    private var item: NSStatusItem?
    private var observer: AnyCancellable?

    init(controller: SenderController) {
        self.controller = controller
        super.init()
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: ContentView(controller: controller, updater: nil))
        // objectWillChange fires before the change: read it on the next turn.
        observer = controller.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor in self?.update() }
            }
        update()
    }

    private func update() {
        guard controller.presentation == .menuBar else {
            popover.performClose(nil)
            if let item { NSStatusBar.system.removeStatusItem(item) }
            item = nil
            return
        }
        let item = self.item ?? makeItem()
        item.button?.image = NSImage(named: controller.running
            ? "OpenDisplaySymbolFilled" : "OpenDisplaySymbol")
        item.button?.image?.isTemplate = true
    }

    private func makeItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(toggle)
        self.item = item
        return item
    }

    @objc private func toggle() {
        guard let button = item?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }
}
