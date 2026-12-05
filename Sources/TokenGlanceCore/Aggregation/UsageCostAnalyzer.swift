import Foundation

public struct UsageCostEstimate: Equatable, Sendable {
  public let amountsByCurrency: [String: Double]
  public let unpricedEventCount: Int
  public let eventCount: Int

  public init(
    amountsByCurrency: [String: Double] = [:], unpricedEventCount: Int = 0, eventCount: Int = 0
  ) {
    self.amountsByCurrency = amountsByCurrency
    self.unpricedEventCount = unpricedEventCount
    self.eventCount = eventCount
  }
}

public struct UsageCostBreakdown: Sendable {
  public let total: UsageCostEstimate
  public let byModel: [String: UsageCostEstimate]
  public let byProject: [String: UsageCostEstimate]
}

public struct UsageCostAnalyzer: Sendable {
  public init() {}

  public func analyze(events: [UsageEvent], costProfiles: [ModelCostProfile]) -> UsageCostEstimate {
    var totals = CostTotals()
    var cachedProfiles: [String: ModelCostProfile] = [:]
    var unmatchedModels = Set<String>()
    for event in events {
      totals.add(cost(for: event, profiles: costProfiles,
        cachedProfiles: &cachedProfiles, unmatchedModels: &unmatchedModels))
    }
    return totals.estimate
  }

  public func analyzeDashboard(
    events: [UsageEvent], costProfiles: [ModelCostProfile]
  ) -> UsageCostBreakdown {
    var total = CostTotals()
    var models: [String: CostTotals] = [:]
    var projects: [String: CostTotals] = [:]
    var cachedProfiles: [String: ModelCostProfile] = [:]
    var unmatchedModels = Set<String>()

    for event in events {
      let cost = cost(for: event, profiles: costProfiles,
        cachedProfiles: &cachedProfiles, unmatchedModels: &unmatchedModels)
      total.add(cost)
      models[event.model ?? "Unknown model", default: CostTotals()].add(cost)
      if let project = event.projectIdentifierHash {
        projects[project, default: CostTotals()].add(cost)
      }
    }

    return UsageCostBreakdown(
      total: total.estimate,
      byModel: models.mapValues(\.estimate),
      byProject: projects.mapValues(\.estimate))
  }

  private func cost(
    for event: UsageEvent,
    profiles: [ModelCostProfile],
    cachedProfiles: inout [String: ModelCostProfile],
    unmatchedModels: inout Set<String>
  ) -> (currency: String, amount: Double)? {
    guard let model = event.model else { return nil }
    let profile: ModelCostProfile
    if let cached = cachedProfiles[model] {
      profile = cached
    } else if unmatchedModels.contains(model) {
      return nil
    } else if let match = ModelCostProfile.bestMatch(model: model, in: profiles) {
      cachedProfiles[model] = match
      profile = match
    } else {
      unmatchedModels.insert(model)
      return nil
    }

    let tokens = event.tokens
    let cached = max(tokens.cachedInputTokens ?? 0, 0)
    let input = max(tokens.inputTokens ?? 0, 0)
    // shortcut: events omit cache lifetime and billing tier metadata; revise when exposed.
    let uncachedInput = switch event.provider {
    case .openAI, .google: max(input - cached, 0)
    case .anthropic: input
    }
    let inputCost = Double(uncachedInput) / 1_000_000 * profile.inputCostPerMillion
    let outputCost =
      Double(max(tokens.outputTokens ?? 0, 0)) / 1_000_000 * profile.outputCostPerMillion
    let cachedCost = Double(cached) / 1_000_000 * profile.cachedInputCostPerMillion
    let cacheCreationRate =
      profile.cacheCreationCostPerMillion ?? profile.cachedInputCostPerMillion
    let cacheCreationCost =
      Double(max(tokens.cacheCreationTokens ?? 0, 0)) / 1_000_000 * cacheCreationRate
    let amount = inputCost + outputCost + cachedCost + cacheCreationCost
    return (profile.currencyCode, amount)
  }
}

private struct CostTotals {
  private(set) var amounts: [String: Double] = [:]
  private(set) var unpricedEventCount = 0
  private(set) var eventCount = 0

  mutating func add(_ cost: (currency: String, amount: Double)?) {
    eventCount += 1
    guard let cost else {
      unpricedEventCount += 1
      return
    }
    amounts[cost.currency, default: 0] += cost.amount
  }

  var estimate: UsageCostEstimate {
    UsageCostEstimate(
      amountsByCurrency: amounts,
      unpricedEventCount: unpricedEventCount,
      eventCount: eventCount)
  }
}
