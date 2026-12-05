import Foundation
import SwiftUI
import TokenGlanceCore

@MainActor
final class AppDependencies: ObservableObject {
  let database = UsageDatabase()
  let settingsStore = SettingsStore()
  let aggregator = UsageAggregator()
  let pulseAnalyzer = UsagePulseAnalyzer()
  let modelEfficiencyAnalyzer = ModelEfficiencyAnalyzer()
  let projectUsageAnalyzer = ProjectUsageAnalyzer()
  let usageAnomalyAnalyzer = UsageAnomalyAnalyzer()
  let usageBudgetAnalyzer = UsageBudgetAnalyzer()
  let usageCostAnalyzer = UsageCostAnalyzer()
  let budgetNotificationScheduler = BudgetNotificationScheduler()
  let schemaDriftRadar = SchemaDriftRadar()
  let diagnosticsBuilder = DiagnosticsBuilder()
  let weeklyReportBuilder = WeeklyUsageReportBuilder()
  let reportArchive = LocalReportArchive()
  let updateRelaunchMonitor = UpdateRelaunchMonitor()
  let claudeTelemetryReceiver = ClaudeTelemetryReceiver()
  let geminiTelemetryReceiver = ClaudeTelemetryReceiver(
    port: GeminiCLICollector.receiverPort,
    destinationDirectory: GeminiCLICollector.defaultSourceDirectories[0],
    filePrefix: "gemini-cli-otel",
    payloadSanitizer: GeminiTelemetryParser.sanitizedMetricsJSONL(from:))
  let collectors: [any UsageCollector]

  @Published var settings = AppSettings()
  @Published var events: [UsageEvent] = []
  @Published var summary: UsageSummary?
  @Published var menuBarSummary: UsageSummary?
  @Published var usageCostEstimate = UsageCostEstimate()
  @Published var menuBarCostEstimate = UsageCostEstimate()
  @Published var usagePulse = UsagePulse.empty
  @Published var modelEfficiencyRows: [ModelEfficiencyRow] = []
  @Published var projectUsageRows: [ProjectUsageRow] = []
  @Published var usageAnomalies: [UsageAnomaly] = []
  @Published var diagnosticsText = ""
  @Published var collectorDiagnostics: [CollectorDiagnostic] = []
  @Published var lastArchivedReportURL: URL?
  @Published var selectedPeriod: ReportingPeriod = .today
  @Published var selectedTool: ToolIdentifier?
  @Published var selectedModel: String?
  @Published var isRefreshing = false
  @Published var isRefreshingModelPrices = false
  @Published var isLiveRefreshRunning = false
  @Published var lastRefresh: Date?

  private var hasStarted = false
  private var liveRefreshTask: Task<Void, Never>?
  private var modelPriceRefreshTask: Task<Void, Never>?
  private var menuBarPeriod: ReportingPeriod?
  private var menuBarCostProfiles: [ModelCostProfile] = []

  private enum RefreshMode {
    case full
    case live
  }

  deinit {
    liveRefreshTask?.cancel()
    modelPriceRefreshTask?.cancel()
    let receiver = claudeTelemetryReceiver
    let geminiReceiver = geminiTelemetryReceiver
    Task {
      await receiver.stop()
      await geminiReceiver.stop()
    }
  }

  init() {
    collectors = [
      CodexCLICollector(),
      ClaudeCodeCollector(configurator: ClaudeCodeTelemetryConfigurator()),
      GeminiCLICollector(),
      AntigravityCollector(),
    ]
  }

  func start() {
    guard !hasStarted else { return }
    hasStarted = true
    Task {
      do {
        settings = try await settingsStore.load()
        settings.modelCostProfiles = ModelCostCatalog.updating(settings.modelCostProfiles)
        try? await settingsStore.save(settings)
        selectedPeriod = settings.defaultReportingPeriod
        try await database.open()
        _ = try? await claudeTelemetryReceiver.start()
        if settings.enabledCollectors.contains(.geminiCLI) {
          _ = try? await geminiTelemetryReceiver.start()
        }
        await refresh(mode: .full)
        Task {
          await refreshModelPrices()
          scheduleModelPriceRefresh()
        }
        configureLiveRefresh()
        updateRelaunchMonitor.start()
      } catch {
        diagnosticsText = Redactor().redact(error.localizedDescription)
      }
    }
  }

  func refresh() async {
    await refresh(mode: .full)
  }

  func refreshModelPrices() async {
    let now = Date()
    guard !isRefreshingModelPrices,
      settings.modelCostLastRefreshAt.map({ now.timeIntervalSince($0) >= 24 * 60 * 60 }) ?? true
    else { return }
    isRefreshingModelPrices = true
    defer { isRefreshingModelPrices = false }
    settings.modelCostLastRefreshAt = now
    try? await settingsStore.save(settings)
    settings.modelCostProfiles = await ModelCostPricing.refresh(
      profiles: settings.modelCostProfiles)
    try? await settingsStore.save(settings)
    await loadMenuBarSummary()
    await loadSummary(animated: false)
  }

  private func scheduleModelPriceRefresh() {
    modelPriceRefreshTask?.cancel()
    guard let lastRefresh = settings.modelCostLastRefreshAt else { return }
    let delay = max(0, 24 * 60 * 60 - Date().timeIntervalSince(lastRefresh))
    modelPriceRefreshTask = Task { [weak self] in
      do {
        try await Task.sleep(for: .seconds(delay))
      } catch {
        return
      }
      guard let self else { return }
      await self.refreshModelPrices()
      self.scheduleModelPriceRefresh()
    }
  }

  private func refresh(mode: RefreshMode) async {
    guard !isRefreshing else { return }
    isRefreshing = true
    defer { isRefreshing = false }

    var diagnostics: [CollectorDiagnostic] = []
    let cursors = (try? await database.collectionCursors()) ?? []
    let shouldUpdateDiagnostics = mode == .full
    for collector in collectors where settings.enabledCollectors.contains(collector.identifier) {
      var batch = CollectionBatch(events: [])
      do {
        batch = try await collector.collect(since: cursors)
        _ = try await database.importBatch(batch)
      } catch {
        if shouldUpdateDiagnostics {
          diagnostics.append(
            CollectorDiagnostic(
              identifier: collector.identifier,
              status: .parserError,
              sourceKind: .unsupported,
              parserVersion: "unknown",
              explanation: "Collection failed without exposing source content.",
              detectedVersion: nil,
              lastNonSensitiveError: Redactor().redact(error.localizedDescription)
            ))
        }
      }
      if shouldUpdateDiagnostics {
        let baseDiagnostic = await collector.diagnose()
        diagnostics.append(schemaDriftRadar.diagnose(base: baseDiagnostic, batch: batch))
      }
    }

    lastRefresh = Date()
    await checkBudgetAlerts()
    await loadMenuBarSummary()
    await loadSummary(animated: mode == .full)
    if shouldUpdateDiagnostics {
      collectorDiagnostics = diagnostics
      let report = await diagnosticsBuilder.build(
        database: database, collectorDiagnostics: diagnostics)
      diagnosticsText = report.text()
    }
  }

  func loadSummary(animated: Bool = true) async {
    let interval = aggregator.interval(for: selectedPeriod)
    do {
      events = try await database.fetchEvents(from: interval.start, to: interval.end)
      let loadedEvents = events
      let period = selectedPeriod
      let tool = selectedTool
      let model = selectedModel
      let profiles = settings.modelCostProfiles
      let aggregator = self.aggregator
      let modelEfficiencyAnalyzer = self.modelEfficiencyAnalyzer
      let projectUsageAnalyzer = self.projectUsageAnalyzer
      let usageAnomalyAnalyzer = self.usageAnomalyAnalyzer
      let usageCostAnalyzer = self.usageCostAnalyzer
      let (nextSummary, efficiencyRows, projectRows, anomalyRows, costEstimate) =
        await Task.detached(priority: .userInitiated) {
          let summary = aggregator.summarize(
            events: loadedEvents, period: period, toolFilter: tool, modelFilter: model)
          let filteredEvents = loadedEvents.filter { event in
            (tool.map { event.tool == $0 } ?? true)
              && (model.map { event.model == $0 } ?? true)
          }
          let costs = usageCostAnalyzer.analyzeDashboard(
            events: filteredEvents, costProfiles: profiles)
          return (
            summary,
            modelEfficiencyAnalyzer.analyze(
              events: filteredEvents, costProfiles: profiles,
              costEstimatesByModel: costs.byModel),
            projectUsageAnalyzer.analyze(
              events: loadedEvents, toolFilter: tool, modelFilter: model,
              costProfiles: profiles, costEstimatesByProject: costs.byProject),
            usageAnomalyAnalyzer.analyze(
              events: loadedEvents, period: period, toolFilter: tool, modelFilter: model),
            costs.total)
        }.value
      if animated {
        withAnimation(.snappy(duration: 0.25)) {
          summary = nextSummary
          modelEfficiencyRows = efficiencyRows
          projectUsageRows = projectRows
          usageAnomalies = anomalyRows
          usageCostEstimate = costEstimate
        }
      } else {
        summary = nextSummary
        modelEfficiencyRows = efficiencyRows
        projectUsageRows = projectRows
        usageAnomalies = anomalyRows
        usageCostEstimate = costEstimate
      }
    } catch {
      diagnosticsText = Redactor().redact(error.localizedDescription)
    }
  }

  func loadMenuBarSummary() async {
    let period = settings.defaultReportingPeriod
    let interval = aggregator.interval(for: period)
    do {
      let periodEvents = try await database.fetchEvents(from: interval.start, to: interval.end)
      let aggregator = self.aggregator
      let usageCostAnalyzer = self.usageCostAnalyzer
      let pulseAnalyzer = self.pulseAnalyzer
      let profiles = settings.modelCostProfiles
      let (summary, costEstimate, pulse) = await Task.detached(priority: .userInitiated) {
        (
          aggregator.summarize(events: periodEvents, period: period),
          usageCostAnalyzer.analyze(events: periodEvents, costProfiles: profiles),
          pulseAnalyzer.analyze(events: periodEvents)
        )
      }.value
      menuBarSummary = summary
      menuBarCostEstimate = costEstimate
      usagePulse = pulse
      menuBarPeriod = period
      menuBarCostProfiles = profiles
    } catch {
      diagnosticsText = Redactor().redact(error.localizedDescription)
    }
  }

  func completeOnboarding() {
    settings.hasCompletedOnboarding = true
    Task { try? await settingsStore.save(settings) }
  }

  func saveSettings() {
    settings.liveRefreshIntervalSeconds = AppSettings.clampedLiveRefreshInterval(
      settings.liveRefreshIntervalSeconds)
    configureLiveRefresh()
    Task {
      try? await settingsStore.save(settings)
      if menuBarPeriod != settings.defaultReportingPeriod
        || menuBarCostProfiles != settings.modelCostProfiles
      {
        await loadMenuBarSummary()
      }
      if settings.enabledCollectors.contains(.geminiCLI) {
        if !(await geminiTelemetryReceiver.isRunning) {
          _ = try? await geminiTelemetryReceiver.start()
        }
      } else {
        await geminiTelemetryReceiver.stop()
      }
      await loadSummary()
    }
  }

  private func checkBudgetAlerts() async {
    guard settings.budgetAlertsEnabled else { return }
    let now = Date()
    for budget in settings.usageBudgets where budget.isEnabled {
      let start = usageBudgetAnalyzer.periodStart(for: budget.period, at: now)
      guard let events = try? await database.fetchEvents(from: start, to: now) else { continue }
      let alerts = usageBudgetAnalyzer.analyze(
        budget: budget, events: events, costProfiles: settings.modelCostProfiles, now: now)
      for alert in alerts where !settings.deliveredBudgetAlerts.contains(alert.id) {
        if await budgetNotificationScheduler.deliver(alert, language: settings.language) {
          settings.deliveredBudgetAlerts.insert(alert.id)
        }
      }
    }
    if settings.deliveredBudgetAlerts.count > 512 {
      settings.deliveredBudgetAlerts = Set(settings.deliveredBudgetAlerts.sorted().suffix(384))
    }
    try? await settingsStore.save(settings)
  }

  func deleteAllData() {
    Task {
      try? await database.deleteAllData()
      await loadMenuBarSummary()
      await loadSummary()
    }
  }

  func weeklyReportMarkdown() async -> String {
    let interval = aggregator.interval(for: .last30Days)
    do {
      let reportEvents = try await database.fetchEvents(from: interval.start, to: interval.end)
      return weeklyReportBuilder.markdown(events: reportEvents)
    } catch {
      return Redactor().redact(error.localizedDescription)
    }
  }

  func archiveWeeklyReport() async -> String {
    let markdown = await weeklyReportMarkdown()
    do {
      let url = try reportArchive.saveWeeklyReport(markdown)
      lastArchivedReportURL = url
      return markdown
    } catch {
      return Redactor().redact(error.localizedDescription)
    }
  }

  func importUsageMetadata(from url: URL) async {
    do {
      let batch = try await Task.detached(priority: .userInitiated) {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer {
          if hasAccess { url.stopAccessingSecurityScopedResource() }
        }
        let data = try Data(contentsOf: url)
        return try ManualUsageImportParser().parse(data, sourceName: url.lastPathComponent)
      }.value
      let inserted = try await database.importBatch(batch)
      lastRefresh = Date()
      await loadMenuBarSummary()
      await loadSummary()
      diagnosticsText =
        "Imported \(inserted) manual usage events. Invalid rows: \(batch.invalidRecords)."
    } catch {
      diagnosticsText = Redactor().redact(error.localizedDescription)
    }
  }

  func configureLiveRefresh() {
    liveRefreshTask?.cancel()
    liveRefreshTask = nil
    isLiveRefreshRunning = false

    guard settings.liveRefreshEnabled else { return }
    isLiveRefreshRunning = true
    let interval = AppSettings.clampedLiveRefreshInterval(settings.liveRefreshIntervalSeconds)

    liveRefreshTask = Task { [weak self] in
      while !Task.isCancelled {
        do {
          try await Task.sleep(for: .seconds(interval))
        } catch {
          break
        }
        await self?.refresh(mode: .live)
      }
      await MainActor.run {
        self?.isLiveRefreshRunning = false
      }
    }
  }
}
