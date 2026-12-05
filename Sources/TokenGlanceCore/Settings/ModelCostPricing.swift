import Foundation

public enum ModelCostPricing {
  // shortcut: parses official Standard tables; revise when providers change page formats.
  private static let sources: [(ProviderIdentifier, URL)] = [
    (.openAI, URL(string: "https://developers.openai.com/api/docs/pricing.md")!),
    (.anthropic, URL(string: "https://platform.claude.com/docs/en/about-claude/pricing.md")!),
    (.google, URL(string: "https://aistudio.google.com/docs/pricing.md")!),
  ]

  public static func refresh(
    profiles: [ModelCostProfile], now: Date = Date(), session: URLSession = .shared
  ) async -> [ModelCostProfile] {
    var updated = profiles
    let checkedOn = dateString(now)
    for (provider, source) in sources {
      var request = URLRequest(url: source, timeoutInterval: 20)
      request.setValue("text/markdown", forHTTPHeaderField: "Accept")
      do {
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse,
          (200..<300).contains(response.statusCode), data.count <= 2_000_000,
          let markdown = String(data: data, encoding: .utf8)
        else { continue }
        let downloaded = parse(markdown, provider: provider, checkedOn: checkedOn, now: now)
        updated = ModelCostCatalog.merging(downloaded, into: updated)
      } catch {
        continue
      }
    }
    return updated
  }

  static func parse(
    _ markdown: String, provider: ProviderIdentifier, checkedOn: String, now: Date = Date()
  ) -> [ModelCostProfile] {
    switch provider {
    case .openAI: parseOpenAI(markdown, checkedOn: checkedOn)
    case .anthropic: parseAnthropic(markdown, checkedOn: checkedOn)
    case .google: parseGoogle(markdown, checkedOn: checkedOn, now: now)
    }
  }

  private static func parseOpenAI(_ markdown: String, checkedOn: String) -> [ModelCostProfile] {
    guard let start = markdown.range(of: "### Standard pricing data") else { return [] }
    let tail = markdown[start.upperBound...]
    let table = String(tail).components(separatedBy: "\n### ").first ?? ""
    let sourceURL = sources.first { $0.0 == .openAI }!.1.absoluteString
    return table.split(separator: "\n").compactMap { line in
      let columns = line.split(separator: "|", omittingEmptySubsequences: false)
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      guard columns.count >= 6, columns[0].isEmpty,
        columns[1].lowercased() != "model", columns[1].first != "-",
        let input = price(columns[2]), let output = price(columns[3])
      else { return nil }
      let model = columns[1].components(separatedBy: " (").first ?? columns[1]
      guard !model.isEmpty else { return nil }
      return ModelCostProfile(
        modelPattern: model,
        inputCostPerMillion: input,
        outputCostPerMillion: output,
        cachedInputCostPerMillion: price(columns[4]) ?? 0,
        cacheCreationCostPerMillion: price(columns[5]),
        provider: .openAI,
        currencyCode: currency(in: markdown),
        sourceURL: sourceURL,
        checkedOn: checkedOn,
        isPreset: true,
        catalogVersion: ModelCostCatalog.version)
    }
  }

  private static func parseAnthropic(_ markdown: String, checkedOn: String) -> [ModelCostProfile] {
    guard let header = markdown.range(of: "| Model | Base input tokens |") else { return [] }
    let tail = markdown[header.lowerBound...]
    let table = tail.components(separatedBy: "\n## ").first ?? ""
    let sourceURL = sources.first { $0.0 == .anthropic }!.1.absoluteString
    return table.split(separator: "\n").compactMap { line in
      let columns = line.split(separator: "|", omittingEmptySubsequences: false)
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      guard columns.count >= 7, columns[0].isEmpty,
        columns[1].lowercased() != "model", columns[1].first != "-",
        let input = price(columns[2]), let output = price(columns[6])
      else { return nil }
      let displayName = columns[1].components(separatedBy: " (").first ?? columns[1]
      let model =
        displayName
        .replacingOccurrences(of: "[", with: "")
        .replacingOccurrences(of: "]", with: "")
        .lowercased()
        .replacingOccurrences(of: " ", with: "-")
      return ModelCostProfile(
        modelPattern: model,
        inputCostPerMillion: input,
        outputCostPerMillion: output,
        cachedInputCostPerMillion: price(columns[5]) ?? 0,
        cacheCreationCostPerMillion: price(columns[3]),
        provider: .anthropic,
        currencyCode: currency(in: markdown),
        sourceURL: sourceURL,
        checkedOn: checkedOn,
        isPreset: true,
        catalogVersion: ModelCostCatalog.version)
    }
  }

  private static func parseGoogle(_ markdown: String, checkedOn: String, now: Date)
    -> [ModelCostProfile]
  {
    let sourceURL = sources.first { $0.0 == .google }!.1.absoluteString
    return markdown.components(separatedBy: "\n## ").compactMap { section in
      guard let model = capture(#"\{% id="([a-z0-9._-]+)" %\}"#, in: section),
        let standardStart = section.range(
          of: #"\{% tab title="Standard" %\}"#, options: .regularExpression)
      else { return nil }
      let standard =
        section[standardStart.upperBound...].components(separatedBy: "{% /tab %}").first ?? ""
      guard let input = rowPrice("input price", in: standard, now: now),
        let output = rowPrice("output price", in: standard, now: now)
      else { return nil }
      return ModelCostProfile(
        modelPattern: model,
        inputCostPerMillion: input,
        outputCostPerMillion: output,
        cachedInputCostPerMillion: rowPrice("context caching price", in: standard, now: now) ?? 0,
        provider: .google,
        currencyCode: currency(in: standard),
        sourceURL: sourceURL,
        checkedOn: checkedOn,
        isPreset: true,
        catalogVersion: ModelCostCatalog.version)
    }
  }

  private static func rowPrice(_ label: String, in section: String, now: Date) -> Double? {
    let lines = section.components(separatedBy: .newlines)
    for index in lines.indices where lines[index].localizedCaseInsensitiveContains(label) {
      let cell = lines.dropFirst(index + 1).prefix {
        $0.trimmingCharacters(in: .whitespaces) != "---"
      }
      .joined(separator: "\n")
      if let value = currentPrice(in: cell, now: now) { return value }
    }
    return nil
  }

  private static func currentPrice(in text: String, now: Date) -> Double? {
    let lines = text.components(separatedBy: .newlines).filter { $0.contains("$") }
    let first = lines.first.flatMap(price)
    guard let first else { return nil }
    let dateFormatter = DateFormatter()
    dateFormatter.locale = Locale(identifier: "en_US_POSIX")
    dateFormatter.timeZone = TimeZone(secondsFromGMT: 0)
    dateFormatter.dateFormat = "MMMM d, yyyy"
    for line in lines where line.localizedCaseInsensitiveContains("starting") {
      guard let dateText = captureGroup(#"starting\s+([A-Za-z]+\s+\d{1,2},\s+\d{4})"#, in: line),
        let start = dateFormatter.date(from: dateText), start <= now, let value = price(line)
      else { continue }
      return value
    }
    return first
  }

  private static func price(_ text: String) -> Double? {
    guard let value = captureGroup(#"[$€£]\s*([0-9]+(?:\.[0-9]+)?)"#, in: text) else { return nil }
    return Double(value)
  }

  private static func currency(in text: String) -> String {
    if text.contains("€") { return "EUR" }
    if text.contains("£") { return "GBP" }
    return "USD"
  }

  private static func capture(_ pattern: String, in text: String) -> String? {
    captureGroup(pattern, in: text)
  }

  private static func captureGroup(_ pattern: String, in text: String) -> String? {
    guard let expression = try? NSRegularExpression(pattern: pattern),
      let match = expression.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
      let range = Range(match.range(at: 1), in: text)
    else { return nil }
    return String(text[range])
  }

  private static func dateString(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.string(from: date)
  }
}
