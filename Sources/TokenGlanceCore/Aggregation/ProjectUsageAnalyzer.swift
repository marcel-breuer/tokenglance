import Foundation

public struct ProjectUsageRow: Equatable, Identifiable, Sendable {
  public let projectIdentifierHash: String
  public let eventCount: Int
  public let tokens: TokenBreakdown
  public let lastUsed: Date
  public let estimatedCost: Double?
  public let currencyCode: String?

  public var id: String { projectIdentifierHash }
}

public struct ProjectUsageAnalyzer: Sendable {
  private let aggregator: UsageAggregator
  private let costAnalyzer = UsageCostAnalyzer()

  public init(aggregator: UsageAggregator = UsageAggregator()) {
    self.aggregator = aggregator
  }

  public func analyze(
    events: [UsageEvent],
    toolFilter: ToolIdentifier? = nil,
    modelFilter: String? = nil,
    costProfiles: [ModelCostProfile] = [],
    costEstimatesByProject: [String: UsageCostEstimate]? = nil
  ) -> [ProjectUsageRow] {
    let filtered = events.filter { event in
      event.projectIdentifierHash != nil
        && (toolFilter == nil || event.tool == toolFilter)
        && (modelFilter == nil || event.model == modelFilter)
    }
    let groups = Dictionary(grouping: filtered) { $0.projectIdentifierHash! }

    return groups.map { hash, projectEvents in
      let tokens = aggregator.combine(projectEvents.map(\.tokens))
      let costs = costEstimatesByProject?[hash]
        ?? costAnalyzer.analyze(events: projectEvents, costProfiles: costProfiles)
      let currency = costs.amountsByCurrency.count == 1 ? costs.amountsByCurrency.first : nil
      return ProjectUsageRow(
        projectIdentifierHash: hash,
        eventCount: projectEvents.count,
        tokens: tokens,
        lastUsed: projectEvents.map(\.timestamp).max() ?? .distantPast,
        estimatedCost: currency?.value,
        currencyCode: currency?.key)
    }
    .sorted { first, second in
      if first.tokens.calculatedTotal == second.tokens.calculatedTotal {
        return first.projectIdentifierHash < second.projectIdentifierHash
      }
      return first.tokens.calculatedTotal > second.tokens.calculatedTotal
    }
  }

}
