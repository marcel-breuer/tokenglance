import AppKit
import ServiceManagement
import SwiftUI
import TokenGlanceCore

struct SettingsView: View {
  @EnvironmentObject private var dependencies: AppDependencies
  private var strings: AppStrings { AppStrings(dependencies.settings.language) }

  var body: some View {
    Form {
      Picker(strings.languageSetting, selection: $dependencies.settings.language) {
        ForEach(AppLanguage.allCases, id: \.self) { language in
          Text(language.localizedName(using: strings)).tag(language)
        }
      }
      Picker(strings.defaultPeriod, selection: $dependencies.settings.defaultReportingPeriod) {
        ForEach(ReportingPeriod.allCases, id: \.self) { period in
          Text(period.localizedName(using: strings)).tag(period)
        }
      }
      Section(strings.menuBarMetric) {
        Toggle(strings.showMenuBarTokens, isOn: $dependencies.settings.showMenuBarTokens)
        Toggle(strings.showMenuBarCosts, isOn: $dependencies.settings.showMenuBarCosts)
      }
      Picker(strings.retention, selection: $dependencies.settings.retentionPeriod) {
        ForEach(RetentionPeriod.allCases, id: \.self) { period in
          Text(period.localizedName(using: strings)).tag(period)
        }
      }
      Toggle(
        strings.launchAtLogin,
        isOn: Binding(
          get: { dependencies.settings.launchAtLogin },
          set: { enabled in
            do {
              try LaunchAtLoginController.setEnabled(enabled)
              dependencies.settings.launchAtLogin = enabled
            } catch {
              dependencies.diagnosticsText = Redactor().redact(error.localizedDescription)
              dependencies.settings.launchAtLogin = LaunchAtLoginController.isEnabled
            }
            dependencies.saveSettings()
          }
        )
      )
      Section(strings.liveUpdates) {
        Toggle(strings.liveRefresh, isOn: $dependencies.settings.liveRefreshEnabled)
        Stepper(
          strings.everySeconds(Int(dependencies.settings.liveRefreshIntervalSeconds)),
          value: $dependencies.settings.liveRefreshIntervalSeconds,
          in: AppSettings
            .minimumLiveRefreshIntervalSeconds...AppSettings.maximumLiveRefreshIntervalSeconds,
          step: 15
        )
        .disabled(!dependencies.settings.liveRefreshEnabled)
        Text(strings.autoRefreshDescription)
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      Section(strings.costProfiles) {
        Text(strings.costProfileDescription(dependencies.settings.modelCostProfiles.count))
          .font(.caption)
          .foregroundStyle(.secondary)
        Text(strings.pricePresetNote)
          .font(.caption)
          .foregroundStyle(.secondary)
        Button {
          Task { await dependencies.refreshModelPrices() }
        } label: {
          Label(
            dependencies.isRefreshingModelPrices
              ? strings.refreshingPrices : strings.refreshPrices,
            systemImage: dependencies.isRefreshingModelPrices
              ? "arrow.triangle.2.circlepath" : "arrow.clockwise")
        }
        .disabled(dependencies.isRefreshingModelPrices)
        ForEach(dependencies.settings.modelCostProfiles.indices, id: \.self) { index in
          VStack(alignment: .leading, spacing: 6) {
            TextField(
              strings.modelPattern,
              text: pricePatternBinding(at: index)
            )
            .textFieldStyle(.roundedBorder)
            VStack(spacing: 6) {
              priceField(
                strings.inputCost,
                value: priceBinding(at: index, keyPath: \.inputCostPerMillion))
              priceField(
                strings.outputCost,
                value: priceBinding(at: index, keyPath: \.outputCostPerMillion))
              priceField(
                strings.cachedCost,
                value: priceBinding(at: index, keyPath: \.cachedInputCostPerMillion))
              priceField(strings.cacheWriteCost, value: cacheCreationBinding(at: index))
            }
            HStack {
              Button {
                dependencies.settings.modelCostProfiles.remove(at: index)
              } label: {
                Image(systemName: "trash")
              }
              .buttonStyle(.borderless)
            }
            if let source = dependencies.settings.modelCostProfiles[index].sourceURL,
              let url = URL(string: source),
              let date = dependencies.settings.modelCostProfiles[index].checkedOn
            {
              let label = dependencies.settings.modelCostProfiles[index].hasUserOverride
                ? strings.overriddenPriceSourceLabel(date)
                : strings.priceSourceLabel(date)
              Link(label, destination: url)
                .font(.caption)
            }
          }
          .padding(12)
          .glassSurface(.panel)
        }
        Button {
          dependencies.settings.modelCostProfiles.append(
            ModelCostProfile(modelPattern: "gpt", inputCostPerMillion: 0, outputCostPerMillion: 0)
          )
        } label: {
          Label(strings.addCostProfile, systemImage: "plus")
        }
      }
      Section(strings.usageBudgets) {
        Toggle(strings.budgetAlerts, isOn: $dependencies.settings.budgetAlertsEnabled)
        Text(strings.budgetAlertHelp)
          .font(.caption)
          .foregroundStyle(.secondary)
        ForEach(dependencies.settings.usageBudgets.indices, id: \.self) { index in
          VStack(alignment: .leading, spacing: 8) {
            HStack {
              TextField(strings.budgetName, text: $dependencies.settings.usageBudgets[index].name)
              Toggle("", isOn: $dependencies.settings.usageBudgets[index].isEnabled)
                .labelsHidden()
              Button {
                dependencies.settings.usageBudgets.remove(at: index)
              } label: {
                Image(systemName: "trash")
              }
              .buttonStyle(.borderless)
            }
            TextField(
              strings.budgetLimit,
              value: $dependencies.settings.usageBudgets[index].limit,
              format: .number.precision(.fractionLength(0...2)))
            Picker(strings.budgetPeriod, selection: $dependencies.settings.usageBudgets[index].period) {
              Text(strings.dailyBudget).tag(UsageBudgetPeriod.day)
              Text(strings.weeklyBudget).tag(UsageBudgetPeriod.week)
              Text(strings.monthlyBudget).tag(UsageBudgetPeriod.month)
            }
            Picker(strings.budgetMetric, selection: $dependencies.settings.usageBudgets[index].metric) {
              Text(strings.tokenBudget).tag(UsageBudgetMetric.tokens)
              Text(strings.costBudget).tag(UsageBudgetMetric.estimatedCost)
            }
            Picker(strings.budgetAlertMode, selection: $dependencies.settings.usageBudgets[index].alertMode) {
              Text(strings.actualBudgetAlert).tag(UsageBudgetAlertMode.actual)
              Text(strings.forecastBudgetAlert).tag(UsageBudgetAlertMode.forecast)
              Text(strings.eitherBudgetAlert).tag(UsageBudgetAlertMode.either)
            }
            HStack {
              ForEach([50, 80, 100], id: \.self) { threshold in
                Toggle(
                  "\(threshold)%",
                  isOn: budgetThresholdBinding(index: index, threshold: threshold))
              }
            }
          }
          .padding(12)
          .glassSurface(.panel)
          .disabled(!dependencies.settings.budgetAlertsEnabled)
        }
        Button {
          dependencies.settings.usageBudgets.append(UsageBudget())
        } label: {
          Label(strings.addBudget, systemImage: "plus")
        }
      }
      Section(strings.collectors) {
        ForEach(CollectorIdentifier.allCases, id: \.self) { collector in
          Toggle(
            collector.displayName,
            isOn: Binding(
              get: { dependencies.settings.enabledCollectors.contains(collector) },
              set: { enabled in
                if enabled {
                  dependencies.settings.enabledCollectors.insert(collector)
                } else {
                  dependencies.settings.enabledCollectors.remove(collector)
                }
                dependencies.saveSettings()
              }
            ))
        }
      }
      Section(strings.data) {
        Button(strings.deleteAllLocalUsageData, role: .destructive) {
          dependencies.deleteAllData()
        }
        Text(strings.dataStoredUnder)
          .font(.caption)
          .foregroundStyle(.secondary)
      }
    }
    .scrollContentBackground(.hidden)
    .glassBackdrop()
    .padding(16)
    .frame(minWidth: 360, idealWidth: 440, maxWidth: .infinity)
    .onChange(of: dependencies.settings.defaultReportingPeriod) { _, period in
      dependencies.selectedPeriod = period
    }
    .onChange(of: dependencies.settings) { _, _ in dependencies.saveSettings() }
  }

  private func priceField(_ label: String, value: Binding<Double>) -> some View {
    HStack(spacing: 8) {
      Text(label)
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(minWidth: 120, alignment: .leading)
      TextField("", value: value, format: .number.precision(.fractionLength(0...4)))
        .textFieldStyle(.roundedBorder)
        .frame(maxWidth: .infinity)
    }
  }

  private func budgetThresholdBinding(index: Int, threshold: Int) -> Binding<Bool> {
    Binding(
      get: { dependencies.settings.usageBudgets[index].alertThresholds.contains(threshold) },
      set: { enabled in
        var thresholds = dependencies.settings.usageBudgets[index].alertThresholds
        if enabled {
          thresholds.append(threshold)
        } else {
          thresholds.removeAll { $0 == threshold }
        }
        dependencies.settings.usageBudgets[index].alertThresholds = thresholds.sorted()
      })
  }

  private func priceBinding(
    at index: Int, keyPath: WritableKeyPath<ModelCostProfile, Double>
  ) -> Binding<Double> {
    Binding(
      get: { dependencies.settings.modelCostProfiles[index][keyPath: keyPath] },
      set: { value in
        dependencies.settings.modelCostProfiles[index][keyPath: keyPath] = value
        dependencies.settings.modelCostProfiles[index].hasUserOverride = true
      })
  }

  private func pricePatternBinding(at index: Int) -> Binding<String> {
    Binding(
      get: { dependencies.settings.modelCostProfiles[index].modelPattern },
      set: { value in
        dependencies.settings.modelCostProfiles[index].modelPattern = value
        dependencies.settings.modelCostProfiles[index].hasUserOverride = true
      })
  }

  private func cacheCreationBinding(at index: Int) -> Binding<Double> {
    Binding(
      get: { dependencies.settings.modelCostProfiles[index].cacheCreationCostPerMillion ?? 0 },
      set: { value in
        dependencies.settings.modelCostProfiles[index].cacheCreationCostPerMillion = value
        dependencies.settings.modelCostProfiles[index].hasUserOverride = true
      })
  }
}
