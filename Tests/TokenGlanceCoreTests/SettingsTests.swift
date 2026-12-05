import Foundation
import Testing

@testable import TokenGlanceCore

@Suite("Settings")
struct SettingsTests {
  @Test("Older settings decode with live refresh defaults")
  func olderSettingsDecodeWithLiveDefaults() throws {
    let json = """
      {
        "enabledCollectors": ["codex-cli"],
        "refreshIntervalSeconds": 300,
        "menuBarMetric": "totalToday",
        "defaultReportingPeriod": "today",
        "launchAtLogin": false,
        "retentionPeriod": "ninetyDays",
        "hasCompletedOnboarding": true
      }
      """
    let settings = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
    #expect(settings.liveRefreshEnabled)
    #expect(settings.liveRefreshIntervalSeconds == AppSettings.defaultLiveRefreshIntervalSeconds)
    #expect(settings.enabledCollectors == [.codexCLI])
    #expect(settings.menuBarMetric == .totalToday)
    #expect(settings.language == .system)
    #expect(settings.modelCostProfiles.isEmpty)
  }

  @Test("Persisted live refresh intervals are clamped to energy conscious bounds")
  func liveRefreshIntervalClampsToEnergyBounds() throws {
    let fast = try JSONDecoder().decode(
      AppSettings.self,
      from: Data(#"{"liveRefreshIntervalSeconds":5}"#.utf8))
    let slow = try JSONDecoder().decode(
      AppSettings.self,
      from: Data(#"{"liveRefreshIntervalSeconds":600}"#.utf8))

    #expect(fast.liveRefreshIntervalSeconds == AppSettings.minimumLiveRefreshIntervalSeconds)
    #expect(slow.liveRefreshIntervalSeconds == AppSettings.maximumLiveRefreshIntervalSeconds)
  }

  @Test("Missing menu bar mode defaults to usage strip")
  func missingMenuBarModeDefaultsToUsageStrip() throws {
    let settings = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
    #expect(settings.menuBarMetric == .usageStrip)
  }

  @Test("Legacy icon-only menu bar mode decodes but is not selectable")
  func legacyIconOnlyMenuBarModeDecodesButIsNotSelectable() throws {
    let json = """
      {
        "menuBarMetric": "iconOnly"
      }
      """
    let settings = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
    #expect(settings.menuBarMetric == .iconOnly)
    #expect(!MenuBarMetric.selectableCases.contains(.iconOnly))
    #expect(MenuBarMetric.selectableCases.first == .usageStrip)
  }

  @Test("Usage strip and sparkline menu bar modes are selectable")
  func modernMenuBarModesAreSelectable() {
    #expect(MenuBarMetric.selectableCases.contains(.usageStrip))
    #expect(MenuBarMetric.selectableCases.contains(.sparklineToday))
    #expect(MenuBarMetric.selectableCases.contains(.estimatedCostToday))
  }

  @Test("Language setting decodes from persisted settings")
  func languageSettingDecodes() throws {
    let json = """
      {
        "language": "german"
      }
      """
    let settings = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
    #expect(settings.language == .german)
  }

  @Test("Cost profiles decode from persisted settings")
  func costProfilesDecode() throws {
    let json = """
      {
        "modelCostProfiles": [
          {
            "modelPattern": "gpt",
            "inputCostPerMillion": 2.0,
            "outputCostPerMillion": 10.0,
            "cachedInputCostPerMillion": 0.5
          }
        ]
      }
      """
    let settings = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
    #expect(settings.modelCostProfiles.count == 1)
    #expect(settings.modelCostProfiles[0].matches(model: "gpt-5"))
    #expect(settings.modelCostProfiles[0].currencyCode == "USD")
    #expect(!settings.modelCostProfiles[0].isPreset)
  }

  @Test("Price catalog updates untouched presets and preserves user overrides")
  func priceCatalogPreservesCustomProfiles() {
    let custom = ModelCostProfile(
      modelPattern: "my-private-model", inputCostPerMillion: 7, outputCostPerMillion: 9)
    let profiles = ModelCostCatalog.updating([custom])
    #expect(profiles.first == custom)
    #expect(ModelCostCatalog.updating(profiles) == profiles)
    #expect(profiles.filter(\.isPreset).count == ModelCostCatalog.presets.count)

    var overridden = profiles
    overridden[1].inputCostPerMillion = 999
    overridden[1].hasUserOverride = true
    #expect(ModelCostCatalog.updating(overridden)[1].inputCostPerMillion == 999)
  }

  @Test("Bundled price presets do not replace newer downloaded prices")
  func newerOnlinePricesSurviveFallbackRefresh() {
    var online = ModelCostCatalog.presets[0]
    online.inputCostPerMillion = 2
    online.checkedOn = "2026-12-05"

    let updated = ModelCostCatalog.updating([online])

    #expect(updated[0].inputCostPerMillion == 2)
    #expect(updated[0].checkedOn == "2026-12-05")
  }
}
