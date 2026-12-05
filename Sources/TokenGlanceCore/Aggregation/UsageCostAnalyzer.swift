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

public struct UsageCostAnalyzer: Sendable {
  public init() {}

  public func analyze(events: [UsageEvent], costProfiles: [ModelCostProfile]) -> UsageCostEstimate {
    var amounts: [String: Double] = [:]
    var unpriced = 0
    for event in events {
      guard let model = event.model,
        let profile = ModelCostProfile.bestMatch(model: model, in: costProfiles)
      else {
        unpriced += 1
        continue
      }
      let tokens = event.tokens
      let cached = max(tokens.cachedInputTokens ?? 0, 0)
      let input = max(tokens.inputTokens ?? 0, 0)
      // shortcut: events omit cache lifetime and billing tier metadata; revise when exposed.
      let uncachedInput =
        switch event.provider {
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
      amounts[profile.currencyCode, default: 0] += amount
    }
    return UsageCostEstimate(
      amountsByCurrency: amounts,
      unpricedEventCount: unpriced,
      eventCount: events.count)
  }
}
