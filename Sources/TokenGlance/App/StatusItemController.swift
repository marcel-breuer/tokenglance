import AppKit
import Combine
import SwiftUI
import TokenGlanceCore

@MainActor
final class StatusItemController: NSObject, ObservableObject, NSPopoverDelegate {
  private let dependencies: AppDependencies
  private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private let popover = NSPopover()
  private var cancellables: Set<AnyCancellable> = []
  private var popoverWindowObserver: NSObjectProtocol?

  init(dependencies: AppDependencies) {
    self.dependencies = dependencies
    super.init()
    configurePopover()
    configureStatusItem()
    bindUpdates()
    dependencies.start()
  }

  private func configurePopover() {
    popover.behavior = .transient
    popover.delegate = self
    popover.contentSize = NSSize(width: 460, height: 640)
    popover.contentViewController = NSHostingController(
      rootView: DashboardView()
        .environmentObject(dependencies)
        .frame(width: 460, height: 640)
    )
  }

  private func configureStatusItem() {
    statusItem.autosaveName = "dev.marcelbreuer.tokenglance.statusItem"
    guard let button = statusItem.button else { return }
    button.image = symbolImage()
    button.imagePosition = .imageLeading
    button.target = self
    button.action = #selector(statusItemClicked(_:))
    button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    updateStatusItem()
  }

  private func bindUpdates() {
    dependencies.$menuBarSummary
      .combineLatest(dependencies.$settings)
      .receive(on: RunLoop.main)
      .sink { [weak self] _, _ in
        self?.updateStatusItem()
      }
      .store(in: &cancellables)

    dependencies.$usagePulse
      .receive(on: RunLoop.main)
      .sink { [weak self] _ in
        self?.updateStatusItem()
      }
      .store(in: &cancellables)

    dependencies.$menuBarCostEstimate
      .receive(on: RunLoop.main)
      .sink { [weak self] _ in
        self?.updateStatusItem()
      }
      .store(in: &cancellables)
  }

  private func updateStatusItem() {
    guard let button = statusItem.button else { return }
    let strings = AppStrings(dependencies.settings.language)
    let summary = dependencies.menuBarSummary
    let totalTokens = summary?.totals.calculatedTotal ?? 0
    let pulseTooltip = strings.menuBarAnalyticsTooltip(
      totalTokens: totalTokens,
      period: dependencies.settings.defaultReportingPeriod,
      pulse: dependencies.usagePulse,
      summary: summary
    )
    let tooltip = "TokenGlance \(pulseTooltip)"

    let metric = menuBarMetricText(summary: summary, strings: strings)
    statusItem.length = NSStatusItem.variableLength
    button.title = metric.label.isEmpty ? "" : " \(metric.label)"
    button.image = MenuBarSparklineRenderer.usageStripImage(
      summary: summary,
      pulse: dependencies.usagePulse)
    button.imagePosition = .imageLeading
    button.toolTip = tooltip
    button.sizeToFit()
  }

  private func menuBarMetricText(summary: UsageSummary?, strings: AppStrings) -> (
    label: String, accessibilityText: String
  ) {
    func label(_ value: Int) -> String {
      value.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)))
    }

    var labels: [String] = []
    var accessibility: [String] = []
    if dependencies.settings.showMenuBarTokens {
      let tokens = summary?.totals.calculatedTotal ?? 0
      let text = label(tokens)
      labels.append(text)
      accessibility.append(
        strings.totalTokensAccessibility(
          tokens, period: dependencies.settings.defaultReportingPeriod))
    }
    if dependencies.settings.showMenuBarCosts {
      let text = strings.costEstimateText(dependencies.menuBarCostEstimate)
      labels.append(text)
      accessibility.append(
        strings.estimatedCostAccessibility(
          text, period: dependencies.settings.defaultReportingPeriod))
    }
    return (
      labels.joined(separator: " · "),
      accessibility.isEmpty ? strings.menuBarStripAccessibility : accessibility.joined(separator: ", ")
    )
  }

  private func symbolImage() -> NSImage? {
    let image = NSImage(systemSymbolName: "chart.bar.xaxis", accessibilityDescription: nil)
    image?.isTemplate = true
    return image
  }

  @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
    guard let event = NSApp.currentEvent else { return }
    switch event.type {
    case .rightMouseUp:
      showContextMenu(from: sender)
    default:
      togglePopover(from: sender)
    }
  }

  private func togglePopover(from button: NSStatusBarButton) {
    if popover.isShown {
      popover.performClose(nil)
    } else {
      dependencies.start()
      popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
      if let window = popover.contentViewController?.view.window {
        popoverWindowObserver = NotificationCenter.default.addObserver(
          forName: NSWindow.didResignKeyNotification,
          object: window,
          queue: .main
        ) { [weak self] _ in
          Task { @MainActor [weak self] in
            guard let self, self.popover.isShown else { return }
            self.popover.performClose(nil)
          }
        }
        window.makeKey()
      }
    }
  }

  func popoverDidClose(_ notification: Notification) {
    guard let popoverWindowObserver else { return }
    NotificationCenter.default.removeObserver(popoverWindowObserver)
    self.popoverWindowObserver = nil
  }

  private func showContextMenu(from button: NSStatusBarButton) {
    if popover.isShown {
      popover.performClose(nil)
    }
    let strings = AppStrings(dependencies.settings.language)
    let menu = NSMenu()
    menu.addItem(
      NSMenuItem(
        title: strings.quitTokenGlance,
        action: #selector(quitTokenGlance(_:)),
        keyEquivalent: "q"
      ))
    for item in menu.items {
      item.target = self
    }
    menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
  }

  @objc private func quitTokenGlance(_ sender: NSMenuItem) {
    NSApp.terminate(sender)
  }
}
