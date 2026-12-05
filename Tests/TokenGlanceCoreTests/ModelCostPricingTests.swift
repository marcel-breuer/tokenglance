import Foundation
import Testing

@testable import TokenGlanceCore

@Suite("Model price catalog")
struct ModelCostPricingTests {
  @Test("OpenAI markdown parses standard token and cache prices")
  func parsesOpenAIPrices() {
    let markdown = """
      ### Standard pricing data
      | Model | Short context input | Short context output | Short context cached input | Short context 30m write | Short context 12h write |
      | --- | --- | --- | --- | --- | --- |
      | gpt-6.1-sol | $2.00 | $10.00 | $0.10 | $2.50 | $5.00 |
      ### Batch pricing data
      | gpt-6.1-sol | $1.00 | $5.00 | $0.05 | $1.25 | $2.50 |
      """

    let profiles = ModelCostPricing.parse(
      markdown, provider: .openAI, checkedOn: "2026-12-05")

    #expect(profiles.count == 1)
    #expect(profiles[0].modelPattern == "gpt-6.1-sol")
    #expect(profiles[0].inputCostPerMillion == 2)
    #expect(profiles[0].cachedInputCostPerMillion == 0.1)
    #expect(profiles[0].cacheCreationCostPerMillion == 2.5)
    #expect(profiles[0].currencyCode == "USD")
  }

  @Test("Anthropic markdown parses cache hit and write prices")
  func parsesAnthropicPrices() {
    let markdown = """
      | Model | Base input tokens | 5m cache writes | 1h cache writes | Cache hits and refreshes | Output tokens |
      | :---- | :---- | :---- | :---- | :---- | :---- |
      | Claude Sonnet 5.5 | $2 / MTok | $2.50 / MTok | $4 / MTok | $0.10 / MTok | $10 / MTok |
      ## Additional notes
      """

    let profiles = ModelCostPricing.parse(
      markdown, provider: .anthropic, checkedOn: "2026-12-05")

    #expect(profiles.count == 1)
    #expect(profiles[0].modelPattern == "claude-sonnet-5.5")
    #expect(profiles[0].outputCostPerMillion == 10)
    #expect(profiles[0].cachedInputCostPerMillion == 0.1)
    #expect(profiles[0].cacheCreationCostPerMillion == 2.5)
  }

  @Test("Google markdown selects the active standard price and source currency")
  func parsesGooglePrices() {
    let markdown = """
      ## Gemini 3.8 Flash {% id="gemini-3.8-flash" %}
      {% tab title="Standard" %}
      * Feature
      * Free Tier
      * Paid Tier, per 1M tokens in USD
      ---
      * Input price
      * Free of charge
      * $0.75 through December 31, 2026.
      $1.50 starting January 1, 2027.
      ---
      * Output price (including thinking tokens)
      * Free of charge
      * $3.75 through December 31, 2026.
      $7.50 starting January 1, 2027.
      ---
      * Context caching price
      * Free of charge
      * $0.075 through December 31, 2026.
      $0.15 starting January 1, 2027.
      {% /tab %}
      """

    let beforeChange = ModelCostPricing.parse(
      markdown, provider: .google, checkedOn: "2026-12-05",
      now: ISO8601DateFormatter().date(from: "2026-12-05T00:00:00Z")!)
    let afterChange = ModelCostPricing.parse(
      markdown, provider: .google, checkedOn: "2027-01-02",
      now: ISO8601DateFormatter().date(from: "2027-01-02T00:00:00Z")!)

    #expect(beforeChange.first?.inputCostPerMillion == 0.75)
    #expect(beforeChange.first?.outputCostPerMillion == 3.75)
    #expect(beforeChange.first?.cachedInputCostPerMillion == 0.075)
    #expect(afterChange.first?.inputCostPerMillion == 1.5)
  }

  @Test("Online prices preserve custom profiles and user overrides")
  func mergesRemotePricesSafely() {
    let custom = ModelCostProfile(
      modelPattern: "private-model", inputCostPerMillion: 9, outputCostPerMillion: 9)
    var overridden = ModelCostCatalog.presets[0]
    overridden.hasUserOverride = true
    overridden.inputCostPerMillion = 99
    let online = ModelCostProfile(
      modelPattern: "gpt-6.1-sol", inputCostPerMillion: 2, outputCostPerMillion: 10,
      provider: .openAI, checkedOn: "2026-12-05", isPreset: true)

    let merged = ModelCostCatalog.merging([online], into: [custom, overridden])

    #expect(merged.count == 2)
    #expect(merged[0] == custom)
    #expect(merged[1].inputCostPerMillion == 99)
  }

  @Test("Estimated costs separate cached OpenAI input and preserve USD")
  func estimatesCachedInput() {
    let event = UsageEvent(
      id: "event", collector: .codexCLI, tool: .codexCLI, provider: .openAI,
      model: "gpt-6.1-sol", timestamp: Date(),
      tokens: TokenBreakdown(
        inputTokens: 1_000, outputTokens: 500, cachedInputTokens: 400,
        cacheCreationTokens: 100),
      sessionIdentifierHash: nil, projectIdentifierHash: nil, sourceKind: .localJSONL,
      sourceFingerprint: "fixture", accuracy: .exact, parserVersion: "test")
    let profile = ModelCostProfile(
      modelPattern: "gpt-6.1-sol", inputCostPerMillion: 1, outputCostPerMillion: 2,
      cachedInputCostPerMillion: 0.1, cacheCreationCostPerMillion: 0.5, currencyCode: "USD")

    let estimate = UsageCostAnalyzer().analyze(events: [event], costProfiles: [profile])

    #expect(abs((estimate.amountsByCurrency["USD"] ?? 0) - 0.00169) < 0.000000001)
    #expect(estimate.unpricedEventCount == 0)
  }
}
