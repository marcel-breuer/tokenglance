import AppKit
import ServiceManagement
import SwiftUI
import TokenGlanceCore

struct SettingsView: View {
  @EnvironmentObject private var dependencies: AppDependencies
  @AppStorage("settings.general.expanded") private var generalExpanded = true
  @AppStorage("settings.menuBar.expanded") private var menuBarExpanded = true
  @AppStorage("settings.liveUpdates.expanded") private var liveUpdatesExpanded = true
  @AppStorage("settings.costProfiles.expanded") private var costProfilesExpanded = false
  @AppStorage("settings.usageBudgets.expanded") private var usageBudgetsExpanded = false
  @AppStorage("settings.collectors.expanded") private var collectorsExpanded = false
  @AppStorage("settings.data.expanded") private var dataExpanded = false
  @State private var profileSearch = ""
  @State private var expandedProfileFamilies = Set<String>()

  private var strings: AppStrings { AppStrings(dependencies.settings.language) }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        section(strings.general, isExpanded: $generalExpanded) {
          labeledRow(strings.languageSetting) {
            Picker("", selection: $dependencies.settings.language) {
              ForEach(AppLanguage.allCases, id: \.self) { language in
                Text(language.localizedName(using: strings)).tag(language)
              }
            }
          }
          labeledRow(strings.defaultPeriod) {
            Picker("", selection: $dependencies.settings.defaultReportingPeriod) {
              ForEach(ReportingPeriod.allCases, id: \.self) { period in
                Text(period.localizedName(using: strings)).tag(period)
              }
            }
          }
          labeledRow(strings.retention) {
            Picker("", selection: $dependencies.settings.retentionPeriod) {
              ForEach(RetentionPeriod.allCases, id: \.self) { period in
                Text(period.localizedName(using: strings)).tag(period)
              }
            }
          }
          launchAtLoginToggle
        }

        section(strings.menuBar, isExpanded: $menuBarExpanded) {
          Toggle(strings.showMenuBarTokens, isOn: $dependencies.settings.showMenuBarTokens)
          Toggle(strings.showMenuBarCosts, isOn: $dependencies.settings.showMenuBarCosts)
        }

        section(strings.liveUpdates, isExpanded: $liveUpdatesExpanded) {
          Toggle(strings.liveRefresh, isOn: $dependencies.settings.liveRefreshEnabled)
          Stepper(
            strings.everySeconds(Int(dependencies.settings.liveRefreshIntervalSeconds)),
            value: $dependencies.settings.liveRefreshIntervalSeconds,
            in: AppSettings.minimumLiveRefreshIntervalSeconds...AppSettings.maximumLiveRefreshIntervalSeconds,
            step: 15
          )
          .disabled(!dependencies.settings.liveRefreshEnabled)
          note(strings.autoRefreshDescription)
        }

        section(strings.costProfiles, isExpanded: costProfilesExpansion) {
          costProfilesContent
        }

        section(strings.usageBudgets, isExpanded: $usageBudgetsExpanded) {
          usageBudgetsContent
        }

        section(strings.collectors, isExpanded: $collectorsExpanded) {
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

        section(strings.data, isExpanded: $dataExpanded) {
          Button(strings.deleteAllLocalUsageData, role: .destructive) {
            dependencies.deleteAllData()
          }
          note(strings.dataStoredUnder)
        }
      }
      .toggleStyle(.checkbox)
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .glassBackdrop()
    .frame(minWidth: 360, idealWidth: 440, maxWidth: .infinity)
    .onChange(of: dependencies.settings.defaultReportingPeriod) { _, period in
      dependencies.selectedPeriod = period
    }
    .onChange(of: dependencies.settings) { _, _ in dependencies.saveSettings() }
  }

  private func section<Content: View>(
    _ title: String, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Button {
        isExpanded.wrappedValue.toggle()
      } label: {
        HStack(spacing: 8) {
          Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .rotationEffect(.degrees(isExpanded.wrappedValue ? 90 : 0))
            .frame(width: 12)
          Text(title).font(.headline)
          Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(.isHeader)
      .accessibilityValue(isExpanded.wrappedValue ? "expanded" : "collapsed")
      if isExpanded.wrappedValue {
        VStack(alignment: .leading, spacing: 10) {
          content()
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .glassSurface(.panel)
  }

  private func labeledRow<Control: View>(
    _ label: String, @ViewBuilder control: () -> Control
  ) -> some View {
    HStack {
      Text(label)
      Spacer(minLength: 8)
      control().labelsHidden().fixedSize()
    }
  }

  private func note(_ text: String) -> some View {
    Text(text)
      .font(.caption)
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)
  }

  private var launchAtLoginToggle: some View {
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
  }

  private var costProfilesExpansion: Binding<Bool> {
    Binding(
      get: { profileSearch.isEmpty ? costProfilesExpanded : true },
      set: { costProfilesExpanded = $0 }
    )
  }

  private var costProfilesContent: some View {
    Group {
      note(strings.costProfileCount(dependencies.settings.modelCostProfiles.count))
      HStack {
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
        Button {
          dependencies.settings.modelCostProfiles.append(
            ModelCostProfile(modelPattern: "gpt", inputCostPerMillion: 0, outputCostPerMillion: 0)
          )
          expandedProfileFamilies.insert("gpt")
        } label: {
          Label(strings.addCostProfile, systemImage: "plus")
        }
        Spacer(minLength: 0)
      }
      .controlSize(.small)
      note(strings.pricePresetNote)
      TextField(strings.searchCostProfiles, text: $profileSearch)
        .textFieldStyle(.roundedBorder)

      ForEach(profileFamilies, id: \.self) { family in
        DisclosureGroup(isExpanded: familyExpansion(for: family)) {
          ForEach(profileIndices(for: family), id: \.self) { index in
            costProfileRow(at: index)
              .id("\(index)-\(dependencies.settings.modelCostProfiles[index].modelPattern)")
          }
        } label: {
          HStack {
            Text(strings.profileFamily(family))
            Spacer()
            Text(profileIndices(for: family).count.formatted())
              .foregroundStyle(.secondary)
          }
        }
      }
    }
  }

  private var matchingProfileIndices: [Int] {
    let matches = dependencies.settings.modelCostProfiles.indices.filter { index in
      profileSearch.isEmpty
        || dependencies.settings.modelCostProfiles[index].modelPattern.localizedCaseInsensitiveContains(
          profileSearch)
    }
    return matches
  }

  private var profileFamilies: [String] {
    let order = ["gpt", "claude", "gemini", "other"]
    let families = Set(matchingProfileIndices.map { profileFamily(for: $0) })
    return families.sorted {
      (order.firstIndex(of: $0) ?? order.count) < (order.firstIndex(of: $1) ?? order.count)
    }
  }

  private func profileIndices(for family: String) -> [Int] {
    matchingProfileIndices.filter { profileFamily(for: $0) == family }
  }

  private func profileFamily(for index: Int) -> String {
    let pattern = dependencies.settings.modelCostProfiles[index].modelPattern.lowercased()
    let prefix = pattern.split(whereSeparator: { $0 == "-" || $0 == "/" || $0 == "." }).first ?? ""
    if prefix.hasPrefix("gpt") { return "gpt" }
    if prefix.hasPrefix("claude") { return "claude" }
    if prefix.hasPrefix("gemini") { return "gemini" }
    return "other"
  }

  private func familyExpansion(for key: String) -> Binding<Bool> {
    Binding(
      get: { !profileSearch.isEmpty || expandedProfileFamilies.contains(key) },
      set: { expanded in
        if expanded {
          expandedProfileFamilies.insert(key)
        } else {
          expandedProfileFamilies.remove(key)
        }
      }
    )
  }

  private func costProfileRow(at index: Int) -> some View {
    let profile = dependencies.settings.modelCostProfiles[index]
    return DisclosureGroup {
      VStack(alignment: .leading, spacing: 8) {
        ProfilePatternField(title: strings.modelPattern, value: profile.modelPattern) { value in
          dependencies.settings.modelCostProfiles[index].modelPattern = value
          dependencies.settings.modelCostProfiles[index].hasUserOverride = true
        }
        priceField(strings.inputCost, value: priceBinding(at: index, keyPath: \.inputCostPerMillion))
        priceField(strings.outputCost, value: priceBinding(at: index, keyPath: \.outputCostPerMillion))
        priceField(strings.cachedCost, value: priceBinding(at: index, keyPath: \.cachedInputCostPerMillion))
        priceField(strings.cacheWriteCost, value: cacheCreationBinding(at: index))
        HStack {
          if let source = profile.sourceURL,
            let url = URL(string: source),
            let date = profile.checkedOn
          {
            let label = profile.hasUserOverride
              ? strings.overriddenPriceSourceLabel(date) : strings.priceSourceLabel(date)
            Link(label, destination: url)
              .font(.caption)
          }
          Spacer()
          Button(role: .destructive) {
            dependencies.settings.modelCostProfiles.remove(at: index)
          } label: {
            Image(systemName: "trash")
          }
          .buttonStyle(.borderless)
          .accessibilityLabel(strings.deleteCostProfile)
        }
      }
      .padding(12)
      .glassSurface(.inset)
    } label: {
      HStack {
        Text(profile.modelPattern)
        Spacer(minLength: 8)
        Text(strings.costProfilePriceSummary(
          profile.inputCostPerMillion.formatted(.currency(code: profile.currencyCode).precision(.fractionLength(0...4))),
          profile.outputCostPerMillion.formatted(.currency(code: profile.currencyCode).precision(.fractionLength(0...4)))
        ))
        .font(.caption)
        .foregroundStyle(.secondary)
      }
    }
  }

  private var usageBudgetsContent: some View {
    Group {
      Toggle(strings.budgetAlerts, isOn: $dependencies.settings.budgetAlertsEnabled)
      Text(strings.budgetAlertHelp)
        .font(.caption)
        .foregroundStyle(.secondary)
      ForEach(dependencies.settings.usageBudgets.indices, id: \.self) { index in
        usageBudgetRow(at: index)
      }
      Button {
        dependencies.settings.usageBudgets.append(UsageBudget())
      } label: {
        Label(strings.addBudget, systemImage: "plus")
      }
    }
  }

  private func usageBudgetRow(at index: Int) -> some View {
    DisclosureGroup {
      VStack(alignment: .leading, spacing: 8) {
        TextField(strings.budgetName, text: $dependencies.settings.usageBudgets[index].name)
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
          Spacer()
          Button(role: .destructive) {
            dependencies.settings.usageBudgets.remove(at: index)
          } label: {
            Image(systemName: "trash")
          }
          .buttonStyle(.borderless)
          .accessibilityLabel(strings.deleteBudget)
        }
      }
      .padding(12)
      .glassSurface(.inset)
      .disabled(!dependencies.settings.budgetAlertsEnabled)
    } label: {
      HStack(spacing: 8) {
        Text(dependencies.settings.usageBudgets[index].name.isEmpty
          ? strings.budgetName : dependencies.settings.usageBudgets[index].name)
        Spacer(minLength: 8)
        Text(budgetSummary(at: index))
          .font(.caption)
          .foregroundStyle(.secondary)
        Toggle(
          strings.budgetEnabled(
            name: dependencies.settings.usageBudgets[index].name.isEmpty
              ? strings.budgetName : dependencies.settings.usageBudgets[index].name),
          isOn: $dependencies.settings.usageBudgets[index].isEnabled
        )
        .labelsHidden()
      }
    }
  }

  private func budgetSummary(at index: Int) -> String {
    let budget = dependencies.settings.usageBudgets[index]
    let amount = budget.limit.formatted(.number.precision(.fractionLength(0...2)))
    let period: String
    switch budget.period {
    case .day: period = strings.dailyBudget
    case .week: period = strings.weeklyBudget
    case .month: period = strings.monthlyBudget
    }
    let unit = budget.metric == .tokens ? strings.tokenBudget : strings.costBudget
    return strings.budgetSummary(amount: amount, unit: unit, period: period)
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

  private func cacheCreationBinding(at index: Int) -> Binding<Double> {
    Binding(
      get: { dependencies.settings.modelCostProfiles[index].cacheCreationCostPerMillion ?? 0 },
      set: { value in
        dependencies.settings.modelCostProfiles[index].cacheCreationCostPerMillion = value
        dependencies.settings.modelCostProfiles[index].hasUserOverride = true
      })
  }
}

/// Edits the pattern in a local draft and commits on return or focus loss, so the row does not
/// jump to another family group while typing.
private struct ProfilePatternField: View {
  let title: String
  let commit: (String) -> Void
  @State private var draft: String
  @FocusState private var focused: Bool

  init(title: String, value: String, commit: @escaping (String) -> Void) {
    self.title = title
    self.commit = commit
    _draft = State(initialValue: value)
  }

  var body: some View {
    TextField(title, text: $draft)
      .textFieldStyle(.roundedBorder)
      .focused($focused)
      .onSubmit { commit(draft) }
      .onChange(of: focused) { _, isFocused in
        if !isFocused { commit(draft) }
      }
  }
}
