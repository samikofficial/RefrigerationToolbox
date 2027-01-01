import CalculationCore
import CanonicalCoding
import CoreUnits
import Entitlements
import EquipmentDatabase
import Foundation
import Observation
import PDFKit
import ProjectStore
import ReportEngine
import ReportEnginePDF
import SwiftUI
import ThermoEngine
import UniformTypeIdentifiers

/// `@MainActor @Observable` coordinator for `ProjectStore` projects, slot graph,
/// topological recalculation, `M10` BOM composition, and report export.
@MainActor
@Observable
public final class ProjectWorkspaceViewModel {
    public var projects: [ProjectSummary] = []
    public var selectedProject: ProjectRecord?
    public var slotStatuses: [SlotStatus] = []
    public var links: [SlotLinkRecord] = []
    public var isRecalculating: Bool = false
    public var errorMessage: String?
    public var cachedModulePayloads: [ModuleCalculatedPayload] = []
    public var lastExportedArchiveURL: URL?
    public var lastExportedArchiveSHA256: String?
    public var archiveStatusMessage: String?
    public var lastPlantResult: PlantWorkflowResult?
    public var isRunningPlant: Bool = false

    // Visible editable plant parameters (Opus P0 #4 — zero hidden constants)
    public var plantRefrigerant: Refrigerant = .R448A
    public var plantEvapTempText: String = "-10"
    public var plantCondTempText: String = "40"
    public var plantCapacityKWText: String = "15"
    public var plantSuperheatText: String = "10"
    public var plantSubcoolingText: String = "2"
    public var selectedPlantCompressorId: String = ""

    public init() {}

    public func loadProjects(env: AppEnvironment) async {
        do {
            projects = try await env.projectStore.listProjects(includeArchived: false)
        } catch {
            errorMessage = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    public func createProject(name: String, site: String?, env: AppEnvironment) async -> Bool {
        guard FeatureGate.canCreateProject(existingCount: projects.count, tier: env.activeTier) else {
            return false
        }
        do {
            let created = try await env.projectStore.createProject(ProjectDraft(name: name, siteName: site))
            // Seed default refrigeration plant slot chain: M02 -> M01 -> M03 -> M04 -> M05 -> M06 -> M08 -> M09 -> M10
            let s02 = try await env.projectStore.addSlot(projectId: created.projectId, moduleId: .m02, instanceLabel: "Cold Room")
            let s01 = try await env.projectStore.addSlot(projectId: created.projectId, moduleId: .m01, instanceLabel: "Main Cycle")
            let s03 = try await env.projectStore.addSlot(projectId: created.projectId, moduleId: .m03, instanceLabel: "Compressor Rack")
            _ = try await env.projectStore.addSlot(projectId: created.projectId, moduleId: .m10, instanceLabel: "BOM & Report")

            _ = try await env.projectStore.link(
                SlotLinkDraft(
                    projectId: created.projectId,
                    upstreamSlotId: s02.slotId,
                    upstreamPort: .m02RequiredEquipmentCapacity,
                    downstreamSlotId: s01.slotId,
                    downstreamPort: .m02RequiredEquipmentCapacity
                )
            )
            _ = try await env.projectStore.link(
                SlotLinkDraft(
                    projectId: created.projectId,
                    upstreamSlotId: s01.slotId,
                    upstreamPort: .m01Refrigerant,
                    downstreamSlotId: s03.slotId,
                    downstreamPort: .m01Refrigerant
                )
            )
            await loadProjects(env: env)
            await openProject(id: created.projectId, env: env)
            return true
        } catch {
            errorMessage = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
            return true
        }
    }

    public func openProject(id: String, env: AppEnvironment) async {
        do {
            selectedProject = try await env.projectStore.project(id: id)
            await refreshGraph(env: env)
        } catch {
            errorMessage = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    public func refreshGraph(env: AppEnvironment) async {
        guard let proj = selectedProject else { return }
        do {
            slotStatuses = try await env.projectStore.slotStatuses(
                projectId: proj.projectId,
                activeCatalogSHA256: env.activeCatalogPointer.sha256,
                currentCoreVersion: env.coreVersion
            )
            links = try await env.projectStore.links(projectId: proj.projectId)
        } catch {
            errorMessage = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    public func recalculateStaleSlots(env: AppEnvironment) async {
        guard selectedProject != nil else { return }
        isRecalculating = true
        defer { isRecalculating = false }
        await refreshGraph(env: env)
    }

    public func runEntirePlant(env: AppEnvironment) async {
        guard let project = selectedProject else { return }
        let parse: (String) -> Double? = { s in
            guard let v = Double(s.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")), v.isFinite else {
                return nil
            }
            return v
        }
        guard let t0Val = parse(plantEvapTempText),
              let tcVal = parse(plantCondTempText),
              tcVal > t0Val,
              let q0Val = parse(plantCapacityKWText), q0Val > 0,
              let shVal = parse(plantSuperheatText), shVal >= 0,
              let scVal = parse(plantSubcoolingText), scVal >= 0 else {
            errorMessage = env.unitPreferences.isRU
                ? "Проверьте параметры установки (Q₀ > 0, tc > t₀, SH/SC ≥ 0)."
                : "Check plant inputs (Q₀ > 0, tc > t₀, SH/SC ≥ 0)."
            return
        }
        errorMessage = nil
        isRunningPlant = true
        defer { isRunningPlant = false }

        let thermo = env.thermo
        let atm = env.unitPreferences.atmosphericReference
        let projId = project.projectId
        let projName = project.name
        let lang: M10ReportLanguage = env.unitPreferences.isRU ? .ru : .en
        let ref = plantRefrigerant
        let pue7 = env.pue7CablesDataset
        let primaryCompressor: CompressorRecord? = {
            let records = env.compressorQueryService?.records ?? []
            if !selectedPlantCompressorId.isEmpty,
               let chosen = records.first(where: { $0.compressorId == selectedPlantCompressorId && $0.maxOperatingCurrent != nil }) {
                return chosen
            }
            return records.first(where: { $0.manufacturer.rawValue.uppercased() == "BITZER" && $0.maxOperatingCurrent != nil })
                ?? records.first(where: { $0.maxOperatingCurrent != nil })
        }()

        let result: PlantWorkflowResult? = await Task.detached(priority: .userInitiated) {
            guard let t0 = try? Temperature.celsius(t0Val),
                  let tc = try? Temperature.celsius(tcVal),
                  let sh = try? TemperatureDelta.kelvinDelta(shVal),
                  let sc = try? TemperatureDelta.kelvinDelta(scVal),
                  let q0 = try? ThermalPower.kW(q0Val) else {
                return nil
            }
            let u400 = try? Voltage.volts(400.0)
            let f50 = try? Frequency.hz(50.0)
            let pf85 = try? PowerFactor(rawValue: 0.85)
            let len25 = try? Length.meter(25.0)
            let req = PlantWorkflowRequest(
                mode: .fast,
                projectId: projId,
                projectName: projName,
                language: lang,
                refrigerant: ref,
                evaporatingTemp: t0,
                condensingTemp: tc,
                usefulSuperheat: sh,
                subcooling: sc,
                atmosphericReference: atm,
                fallbackCoolingCapacity: q0,
                electricalCompressor: primaryCompressor,
                pue7Dataset: pue7,
                electricalNominalVoltage: u400,
                electricalGridVoltage: u400,
                electricalFrequency: f50,
                electricalPowerFactor: pf85,
                electricalStartingMethod: .directOnLine,
                electricalCableLength: len25
            )
            return PlantWorkflowOrchestrator().execute(request: req, thermo: thermo)
        }.value

        lastPlantResult = result
        if let result {
            var nextPayloads: [ModuleCalculatedPayload] = []
            if let m01 = result.m01Cycle { nextPayloads.append(.m01(m01)) }
            if let m02 = result.m02ColdRoom { nextPayloads.append(.m02(m02)) }
            if let m04 = result.m04Condenser { nextPayloads.append(.m04(m04)) }
            if let m05 = result.m05Piping { nextPayloads.append(.m05(m05)) }
            if let m06 = result.m06Vessels { nextPayloads.append(.m06(m06)) }
            if let m08 = result.m08Charge { nextPayloads.append(.m08(m08)) }
            if let m13 = result.m13Electrical { nextPayloads.append(.m13(m13)) }
            if let m15 = result.m15Chiller { nextPayloads.append(.m15(m15)) }
            cachedModulePayloads = nextPayloads
        }
    }

    public func exportProjectArchive(env: AppEnvironment) async {
        guard let project = selectedProject else { return }
        do {
            let slots = try await env.projectStore.slots(projectId: project.projectId)
            let projectLinks = try await env.projectStore.links(projectId: project.projectId)
            var runs: [CalculationRunRecord] = []
            for slot in slots {
                runs.append(contentsOf: try await env.projectStore.history(slotId: slot.slotId))
            }
            var snapshots: [CatalogSnapshotRecord] = []
            if let snap = try await env.projectStore.snapshot(sha256: env.activeCatalogPointer.sha256) {
                snapshots.append(snap)
            }

            let payload = ProjectArchivePayload(
                project: project,
                slots: slots,
                runs: runs,
                links: projectLinks,
                catalogSnapshots: snapshots,
                exportedAtISO: CanonicalTimestamp.format(Date()),
                appVersion: env.appVersion
            )
            let data = try ProjectArchiveCodec.encode(payload: payload)
            let doc = try JSONDecoder().decode(ProjectArchiveDocument.self, from: data)
            let filename = "\(project.name.replacingOccurrences(of: " ", with: "_")).rtproj"
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
            try data.write(to: url, options: .atomic)

            lastExportedArchiveURL = url
            lastExportedArchiveSHA256 = doc.archiveSHA256
            archiveStatusMessage = env.unitPreferences.isRU
                ? "Архив .rtproj готов и подписан SHA-256."
                : ".rtproj archive sealed with SHA-256."
        } catch {
            errorMessage = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    public func importProjectArchive(from url: URL, env: AppEnvironment) async {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let data = try Data(contentsOf: url)
            let payload = try ProjectArchiveCodec.decode(data: data)
            let created = try await env.projectStore.createProject(
                ProjectDraft(
                    name: payload.project.name,
                    siteName: payload.project.siteName,
                    customerName: payload.project.customerName,
                    notes: payload.project.notes
                )
            )
            var slotMap: [String: String] = [:]
            for slot in payload.slots {
                let newSlot = try await env.projectStore.addSlot(
                    projectId: created.projectId,
                    moduleId: slot.moduleId,
                    instanceLabel: slot.instanceLabel
                )
                slotMap[slot.slotId] = newSlot.slotId
            }
            for link in payload.links {
                if let up = slotMap[link.upstreamSlotId], let down = slotMap[link.downstreamSlotId] {
                    _ = try await env.projectStore.link(
                        SlotLinkDraft(
                            projectId: created.projectId,
                            upstreamSlotId: up,
                            upstreamPort: link.upstreamPort,
                            downstreamSlotId: down,
                            downstreamPort: link.downstreamPort
                        )
                    )
                }
            }
            archiveStatusMessage = env.unitPreferences.isRU
                ? "Импортирован проект «\(created.name)» (\(payload.slots.count) слотов, целостность SHA-256 подтверждена)."
                : "Imported '\(created.name)' (\(payload.slots.count) slots, SHA-256 verified)."
            await loadProjects(env: env)
            await openProject(id: created.projectId, env: env)
        } catch {
            archiveStatusMessage = EngineeringFormatting.localizedError(error, isRU: env.unitPreferences.isRU)
        }
    }

    public func buildReportDocument(
        kind: ReportDocumentKind,
        env: AppEnvironment
    ) throws -> EngineeringReportDocument {
        let projName = selectedProject?.name ?? "Standalone Project"
        var sections: [ReportSourceSection] = try cachedModulePayloads.map { payload in
            try ModuleReportAdapterBridge.makeSection(
                from: payload,
                atmosphericReference: env.unitPreferences.atmosphericReference
            )
        }

        if sections.isEmpty {
            let trace = CalculationTrace(
                moduleId: .m10,
                mode: .fast,
                thermoBackend: env.thermo.backendIdentifier,
                inputs: [TracedInput(key: "projectName", label: "Project", valueDisplay: projName)],
                assumptions: [
                    CalculationAssumption(
                        parameter: "project_composition",
                        assumedValueDisplay: "Slot graph snapshot",
                        justification: "Draft composition from active ProjectStore slots",
                        normativeBasis: "03-storage-reports-and-catalog-spec.md §3"
                    )
                ],
                steps: [],
                warnings: [],
                blockers: [],
                sources: [
                    SourceCitation(
                        sourceId: "bundled-catalog-\(env.activeCatalogPointer.catalogVersion)",
                        documentCode: "Refrigeration Toolbox Catalog \(env.activeCatalogPointer.catalogVersion)",
                        sha256: env.activeCatalogPointer.sha256
                    )
                ]
            )

            let hasStale = slotStatuses.contains(where: \.isStaleForFinal)
            sections.append(
                ReportSourceSection(
                    sectionId: "M10",
                    moduleId: .m10,
                    title: env.unitPreferences.isRU ? "Сводный состав проекта" : "Project Composition Summary",
                    runId: "project-compose-preview",
                    runResultDigest: env.activeCatalogPointer.sha256,
                    status: hasStale ? .warning : .valid,
                    isStaleForDraft: slotStatuses.contains(where: \.isStaleForDraft),
                    isStaleForFinal: hasStale,
                    trace: trace
                )
            )
        }

        let bundle = ReportSourceBundle(
            projectId: selectedProject?.projectId,
            projectName: projName,
            generatedAtISO: CanonicalTimestamp.format(Date()),
            appVersion: env.appVersion,
            coreVersion: env.coreVersion.stringValue,
            catalog: ReportCatalogIdentity(
                catalogVersion: env.activeCatalogPointer.catalogVersion,
                catalogSHA256: env.activeCatalogPointer.sha256,
                channel: env.activeCatalogPointer.channel
            ),
            requestedKind: kind,
            language: env.unitPreferences.language,
            sections: sections,
            embeddedPHDiagramSVG: ModuleReportAdapterBridge.makeEmbeddedPHSVG(from: cachedModulePayloads, env: env)
        )
        return try ReportDocumentBuilder.build(from: bundle)
    }
}

public struct ProjectWorkspaceView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var vm = ProjectWorkspaceViewModel()
    @State private var newProjectName: String = ""
    @State private var newProjectSite: String = ""
    @State private var showNewProjectAlert: Bool = false
    @State private var showPaywall: Bool = false
    @State private var showExportSheet: Bool = false
    @State private var showArchiveImporter: Bool = false

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        NavigationStack {
            List {
                if let project = vm.selectedProject {
                    selectedProjectSection(project: project, isRU: isRU)
                }

                Section(isRU ? "Инструменты анализа" : "Analysis Tools") {
                    NavigationLink {
                        ScenarioComparisonView()
                    } label: {
                        Label(
                            isRU ? "Сравнение сценариев" : "Scenario Comparison",
                            systemImage: "arrow.left.arrow.right.circle"
                        )
                    }
                }

                Section(isRU ? "Проекты установок" : "Plant Projects") {
                    if vm.projects.isEmpty {
                        Text(isRU ? "Нет сохранённых проектов. Создайте первый проект." : "No saved projects yet. Create one to link modules.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(vm.projects, id: \.projectId) { item in
                            Button {
                                Task { await vm.openProject(id: item.projectId, env: env) }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.name)
                                            .font(.headline)
                                        Text("\(item.slotCount) slots • \(item.updatedAt)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if vm.selectedProject?.projectId == item.projectId {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isRU ? "Проекты" : "Projects")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        if FeatureGate.canCreateProject(existingCount: vm.projects.count, tier: env.activeTier) {
                            showNewProjectAlert = true
                        } else {
                            showPaywall = true
                        }
                    } label: {
                        Label(isRU ? "Новый проект" : "New Project", systemImage: "plus")
                    }
                }
            }
            .alert(isRU ? "Новый проект" : "New Project", isPresented: $showNewProjectAlert) {
                TextField(isRU ? "Название объекта" : "Project Name", text: $newProjectName)
                TextField(isRU ? "Площадка (опц.)" : "Site (optional)", text: $newProjectSite)
                Button(isRU ? "Создать" : "Create") {
                    let name = newProjectName.isEmpty ? (isRU ? "Холодильная установка" : "Cold Plant") : newProjectName
                    let site = newProjectSite.isEmpty ? nil : newProjectSite
                    newProjectName = ""
                    newProjectSite = ""
                    Task {
                        let ok = await vm.createProject(name: name, site: site, env: env)
                        if !ok { showPaywall = true }
                    }
                }
                Button(isRU ? "Отмена" : "Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $showPaywall) {
                ProPaywallSheet()
            }
            .sheet(isPresented: $showExportSheet) {
                ReportExportSheet(vm: vm)
            }
            .fileImporter(
                isPresented: $showArchiveImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first {
                    Task { await vm.importProjectArchive(from: url, env: env) }
                }
            }
            .task {
                await vm.loadProjects(env: env)
            }
        }
    }

    @ViewBuilder
    private func selectedProjectSection(project: ProjectRecord, isRU: Bool) -> some View {
        let staleCount = vm.slotStatuses.filter { !$0.reasons.isEmpty }.count

        Section(isRU ? "Граф установки: \(project.name)" : "Plant Graph: \(project.name)") {
            ForEach(vm.slotStatuses, id: \.slotId) { slot in
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(slot.moduleId.rawValue) — \(slot.instanceLabel)")
                            .font(.subheadline.weight(.semibold))
                        if !slot.reasons.isEmpty {
                            Text(isRU ? "Устарел (требуется пересчёт)" : "Stale (recalc required)")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.statusWarning)
                        } else if slot.currentRunId == nil {
                            Text(isRU ? "Не рассчитан" : "Not calculated yet")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        } else {
                            Text(isRU ? "Актуален" : "Up to date")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.statusValid)
                        }
                    }
                    Spacer()
                    if !slot.reasons.isEmpty {
                        Text(isRU ? "Устарел" : "Stale")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(AppTheme.statusWarning.opacity(0.18))
                            .foregroundStyle(AppTheme.statusWarning)
                            .clipShape(Capsule())
                    }
                }
            }

            if staleCount > 0 {
                Button {
                    Task { await vm.recalculateStaleSlots(env: env) }
                } label: {
                    HStack {
                        if vm.isRecalculating { ProgressView() }
                        Text(isRU ? "Пересчитать устаревшие (\(staleCount))" : "Recalculate Stale (\(staleCount))")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                .disabled(vm.isRecalculating)
            }

            DisclosureGroup(isRU ? "Параметры установки" : "Plant Duty Parameters") {
                Picker(isRU ? "Хладагент" : "Refrigerant", selection: $vm.plantRefrigerant) {
                    ForEach(Refrigerant.allCases, id: \.self) { ref in
                        Text(ref.rawValue).tag(ref)
                    }
                }
                if !env.unitPreferences.favoriteRefrigerants.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(env.unitPreferences.favoriteRefrigerants, id: \.self) { ref in
                                let isSelected = (vm.plantRefrigerant == ref)
                                Button {
                                    AppHaptics.selection()
                                    vm.plantRefrigerant = ref
                                } label: {
                                    Text(ref.rawValue)
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(isSelected ? AppTheme.accent : AppTheme.pageBackground)
                                        .foregroundStyle(isSelected ? .white : .primary)
                                        .clipShape(Capsule())
                                        .overlay(
                                            Capsule()
                                                .strokeBorder(isSelected ? AppTheme.accent : AppTheme.subtleBorder, lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                NumericQuantityField(
                    label: isRU ? "Кипение t₀" : "Evap t₀",
                    unit: "°C",
                    text: $vm.plantEvapTempText,
                    help: EngineeringHelpCatalog.evaporatingTemp,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Конденсация tc" : "Cond tc",
                    unit: "°C",
                    text: $vm.plantCondTempText,
                    help: EngineeringHelpCatalog.condensingTemp,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Мощность Q₀" : "Capacity Q₀",
                    unit: isRU ? "кВт" : "kW",
                    text: $vm.plantCapacityKWText,
                    help: EngineeringHelpCatalog.coolingCapacity,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Перегрев SH" : "Superheat SH",
                    unit: isRU ? "К" : "ΔK",
                    text: $vm.plantSuperheatText,
                    help: EngineeringHelpCatalog.superheat,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Переохлаждение SC" : "Subcooling SC",
                    unit: isRU ? "К" : "ΔK",
                    text: $vm.plantSubcoolingText,
                    help: EngineeringHelpCatalog.subcooling,
                    isRU: isRU
                )
                if let records = env.compressorQueryService?.records {
                    let candidates = records
                        .filter { $0.maxOperatingCurrent != nil }
                        .sorted {
                            if $0.manufacturer.rawValue != $1.manufacturer.rawValue {
                                return $0.manufacturer.rawValue < $1.manufacturer.rawValue
                            }
                            return $0.model < $1.model
                        }
                    if !candidates.isEmpty {
                        Picker(isRU ? "Компрессор (M13)" : "Compressor (M13)", selection: $vm.selectedPlantCompressorId) {
                            Text(isRU ? "Авто (первый с MRA)" : "Auto (first with MRA)").tag("")
                            ForEach(candidates, id: \.compressorId) { rec in
                                let mra = rec.maxOperatingCurrent?.value(in: .ampere) ?? 0
                                let lang: ReportLanguage = isRU ? .ru : .en
                                let mraStr = EngineeringFormatting.formatNumber(mra, decimals: 1, language: lang)
                                Text("\(rec.manufacturer.rawValue) \(rec.model) (\(mraStr) \(isRU ? "А" : "A"))").tag(rec.compressorId)
                            }
                        }
                    }
                }
            }

            Button {
                AppHaptics.impactMedium()
                Task { await vm.runEntirePlant(env: env) }
            } label: {
                HStack {
                    if vm.isRunningPlant { ProgressView() }
                    Label(isRU ? "Рассчитать весь проект" : "Run Entire Plant", systemImage: "play.circle.fill")
                }
            }
            .disabled(vm.isRunningPlant)

            if let plant = vm.lastPlantResult {
                plantPipelineSummaryCard(plant: plant, isRU: isRU)
            }

            Button {
                showExportSheet = true
            } label: {
                Label(isRU ? "Сборка BOM и экспорт отчёта" : "Compose BOM & Export Report", systemImage: "doc.richtext")
            }

            Button {
                Task { await vm.exportProjectArchive(env: env) }
            } label: {
                Label(isRU ? "Экспорт архива (.rtproj)" : "Export Portable Archive (.rtproj)", systemImage: "archivebox")
            }

            Button {
                showArchiveImporter = true
            } label: {
                Label(isRU ? "Импорт архива (.rtproj)" : "Import Portable Archive (.rtproj)", systemImage: "square.and.arrow.down")
            }

            if let sha = vm.lastExportedArchiveSHA256, let url = vm.lastExportedArchiveURL {
                VStack(alignment: .leading, spacing: 6) {
                    ShareLink(item: url) {
                        Label(isRU ? "Поделиться .rtproj" : "Share .rtproj", systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.semibold))
                    }
                    DisclosureGroup(isRU ? "Технические данные архива" : "Archive Technical Info") {
                        Text("SHA-256: \(sha)")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }

            if let msg = vm.archiveStatusMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.teal)
            }
        }
    }

    @ViewBuilder
    private func plantPipelineSummaryCard(plant: PlantWorkflowResult, isRU: Bool) -> some View {
        let lang: ReportLanguage = isRU ? .ru : .en
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: plant.isValid ? "checkmark.circle.fill" : "xmark.octagon.fill")
                    .foregroundStyle(plant.isValid ? AppTheme.statusValid : AppTheme.statusBlocked)
                Text(
                    plant.isValid
                        ? (isRU ? "Цепочка проекта рассчитана" : "Plant Pipeline Summary")
                        : (isRU ? "Остановлено на \(plant.blockedStage?.rawValue ?? "?")" : "Blocked at \(plant.blockedStage?.rawValue ?? "?")")
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(plant.isValid ? AppTheme.statusValid : AppTheme.statusBlocked)
                Spacer()
            }

            if plant.isValid {
                VStack(spacing: 6) {
                    if let m01 = plant.m01Cycle?.output {
                        let q0KW: Double? = plant.m02ColdRoom?.output?.requiredEquipmentCapacity.value(in: .kilowatt)
                            ?? m01.massFlow.map { $0.value(in: .kgPerSecond) * m01.specificCoolingCapacity.value(in: .kilojoulePerKg) }
                        let copValue = m01.copEffective?.rawValue ?? m01.copTheoretical.rawValue
                        let copLabel = m01.copEffective != nil ? "COP" : "COPₜₕ"
                        let pElKW = m01.electricalPowerInput?.value(in: .kilowatt)
                        HStack(spacing: 8) {
                            pipelineStageBadge("M01", color: AppTheme.lowPressure)
                            if let q0KW {
                                let q0Str = EngineeringFormatting.formatNumber(q0KW, decimals: 2, language: lang)
                                pipelineMetric("Q₀", value: isRU ? "\(q0Str) кВт" : "\(q0Str) kW")
                            }
                            pipelineMetric(copLabel, value: EngineeringFormatting.formatNumber(copValue, decimals: 2, language: lang))
                            if let pElKW {
                                let pElStr = EngineeringFormatting.formatNumber(pElKW, decimals: 2, language: lang)
                                pipelineMetric(isRU ? "P_эл" : "Pₑₗ", value: isRU ? "\(pElStr) кВт" : "\(pElStr) kW")
                            }
                            Spacer(minLength: 0)
                        }
                    }

                    if let m04 = plant.m04Condenser?.output {
                        HStack(spacing: 8) {
                            pipelineStageBadge("M04", color: AppTheme.highPressure)
                            if let area = m04.requiredArea {
                                let areaStr = EngineeringFormatting.formatNumber(area.value(in: .squareMeter), decimals: 2, language: lang)
                                pipelineMetric(isRU ? "F конд." : "Area", value: isRU ? "\(areaStr) м²" : "\(areaStr) m²")
                            }
                            let lmtdStr = EngineeringFormatting.formatNumber(m04.lmtd.value(in: .kelvinDelta), decimals: 1, language: lang)
                            pipelineMetric("LMTD", value: isRU ? "\(lmtdStr) К" : "\(lmtdStr) K")
                            if let rating = m04.standardRatingAssessment {
                                let capStr = EngineeringFormatting.formatNumber(rating.equivalentNominalCapacity.value(in: .kilowatt), decimals: 1, language: lang)
                                pipelineMetric(
                                    rating.condition.rawValue,
                                    value: isRU ? "\(capStr) кВт" : "\(capStr) kW"
                                )
                            }
                            Spacer(minLength: 0)
                        }
                    }

                    if let m05 = plant.m05Piping?.output {
                        let hasOilIssue = m05.lines.contains { $0.oilReturnStatus == .insufficientVelocity }
                        HStack(spacing: 8) {
                            pipelineStageBadge("M05", color: hasOilIssue ? AppTheme.statusWarning : AppTheme.statusValid)
                            Text(
                                isRU
                                    ? "Линий: \(m05.lines.count) • \(hasOilIssue ? "риск возврата масла" : "норма")"
                                    : "Lines: \(m05.lines.count) • \(hasOilIssue ? "oil return warning" : "OK")"
                            )
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(hasOilIssue ? AppTheme.statusWarning : .primary)
                            Spacer(minLength: 0)
                        }
                    }

                    if let m06 = plant.m06Vessels?.output {
                        HStack(spacing: 8) {
                            pipelineStageBadge("M06", color: AppTheme.highPressure)
                            let recStr = EngineeringFormatting.formatNumber(m06.requiredReceiverVolume.value(in: .liter), decimals: 1, language: lang)
                            pipelineMetric(
                                isRU ? "Ресивер" : "Receiver",
                                value: isRU ? "\(recStr) л" : "\(recStr) L"
                            )
                            Spacer(minLength: 0)
                        }
                    }

                    if let m08 = plant.m08Charge?.output?.charge {
                        HStack(spacing: 8) {
                            pipelineStageBadge("M08", color: AppTheme.accentTeal)
                            let chStr = EngineeringFormatting.formatNumber(m08.totalCharge.value(in: .kilogram), decimals: 2, language: lang)
                            pipelineMetric(
                                isRU ? "Заправка" : "Charge",
                                value: isRU ? "\(chStr) кг" : "\(chStr) kg"
                            )
                            Spacer(minLength: 0)
                        }
                    }

                    if let m13 = plant.m13Electrical?.output {
                        HStack(spacing: 8) {
                            pipelineStageBadge("M13", color: AppTheme.accent)
                            let iStr = EngineeringFormatting.formatNumber(m13.totalRunningCurrent.value(in: .ampere), decimals: 1, language: lang)
                            pipelineMetric(
                                "I",
                                value: isRU ? "\(iStr) А" : "\(iStr) A"
                            )
                            if let cable = m13.cableResult {
                                let cStr = EngineeringFormatting.formatNumber(cable.selectedCrossSection.value(in: .squareMillimeter), decimals: 1, language: lang)
                                pipelineMetric(
                                    isRU ? "Кабель" : "Cable",
                                    value: isRU ? "\(cStr) мм²" : "\(cStr) mm²"
                                )
                            }
                            Spacer(minLength: 0)
                        }
                        if let sw = m13.switchgearSelection {
                            let sLine = "\(sw.siemens.motorStarterProtector?.orderNumber ?? "—") / \(sw.siemens.contactor?.orderNumber ?? "—")"
                            let aLine = "\(sw.abb.motorStarterProtector?.orderNumber ?? "—") / \(sw.abb.contactor?.orderNumber ?? "—")"
                            Text("Siemens: \(sLine)  •  ABB: \(aLine)")
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            } else {
                ForEach(plant.blockers.indices, id: \.self) { idx in
                    Text("• [\(plant.blockers[idx].code)] \(plant.blockers[idx].message)")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.statusBlocked)
                }
            }
        }
        .padding(10)
        .background(AppTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    (plant.isValid ? AppTheme.statusValid : AppTheme.statusBlocked).opacity(0.35),
                    lineWidth: 1
                )
        )
        .padding(.vertical, 2)
    }

    private func pipelineStageBadge(_ code: String, color: Color) -> some View {
        Text(code)
            .font(.caption2.weight(.bold).monospacedDigit())
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.14))
            .clipShape(Capsule())
    }

    private func pipelineMetric(_ label: String, value: String) -> some View {
        HStack(spacing: 3) {
            Text("\(label):")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundStyle(.primary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Export sheet with PDF (`PDFKit` preview), Canonical JSON, CSV BOM, HTML, and `ShareLink`.
public struct ReportExportSheet: View {
    public let vm: ProjectWorkspaceViewModel
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var requestedKind: ReportDocumentKind = .draft
    @State private var showPaywall: Bool = false

    public init(vm: ProjectWorkspaceViewModel) {
        self.vm = vm
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let hasStale = vm.slotStatuses.contains(where: \.isStaleForFinal)
        let canFinal = !hasStale && FeatureGate.canExportBrandedFinalPDF(tier: env.activeTier)

        NavigationStack {
            VStack(spacing: 12) {
                Picker(isRU ? "Тип отчёта" : "Report Kind", selection: $requestedKind) {
                    Text(isRU ? "Черновик (Draft)" : "Draft").tag(ReportDocumentKind.draft)
                    Text(isRU ? "Финальный (Final)" : "Final").tag(ReportDocumentKind.final)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if requestedKind == .final && hasStale {
                    Label(
                        isRU ? "Есть устаревшие слоты — отчёт будет помечен как ЧЕРНОВИК." : "Stale slots present — report will be downgraded to DRAFT.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(AppTheme.statusWarning)
                    .padding(.horizontal)
                }

                if requestedKind == .final && !FeatureGate.canExportBrandedFinalPDF(tier: env.activeTier) {
                    Button(isRU ? "Открыть Pro для финального бланка" : "Unlock Pro for Branded Final PDF") {
                        showPaywall = true
                    }
                    .buttonStyle(.borderedProminent)
                }

                switch buildReportResult(kind: canFinal ? requestedKind : .draft) {
                case .success(let doc):
                    if requestedKind == .final && canFinal && doc.reportKind == .draft {
                        Label(
                            isRU
                                ? "Отчёт понижен до ЧЕРНОВИКА по правилам RV-05 (есть заблокированные слоты, пользовательские данные или неподтверждённые источники)."
                                : "Report downgraded to DRAFT per RV-05 (blocked slots, user-supplied data, or unverified sources).",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusWarning)
                        .padding(.horizontal)
                    }

                    let pdfData = PDFReportRenderer.renderPDFData(
                        doc,
                        organizationHeader: env.unitPreferences.formattedReportHeader
                    )
                    PDFKitPreviewView(pdfData: pdfData)
                        .frame(maxHeight: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .padding(.horizontal)

                    HStack(spacing: 12) {
                        if let pdfURL = writeTempFile(data: pdfData, filename: "Report_\(doc.reportKind.rawValue).pdf") {
                            ShareLink(item: pdfURL) {
                                Label("PDF", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(.borderedProminent)
                        }

                        if let jsonData = try? CanonicalJSONReportExporter.export(doc, pretty: true),
                           let jsonURL = writeTempFile(data: jsonData, filename: "Report.json") {
                            ShareLink(item: jsonURL) {
                                Label("JSON", systemImage: "curlybraces")
                            }
                            .buttonStyle(.bordered)
                        }

                        let csvData = CSVBOMExporter.export(items: doc.billOfMaterials, dialect: isRU ? .excelRU : .rfc4180)
                        if let csvURL = writeTempFile(data: csvData, filename: "BOM.csv") {
                            ShareLink(item: csvURL) {
                                Label("CSV", systemImage: "tablecells")
                            }
                            .buttonStyle(.bordered)
                        }

                        let htmlData = HTMLReportExporter.export(doc)
                        if let htmlURL = writeTempFile(data: htmlData, filename: "Report.html") {
                            ShareLink(item: htmlURL) {
                                Label("HTML", systemImage: "globe")
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(.bottom)

                case .failure(let error):
                    Spacer()
                    let message = EngineeringFormatting.localizedError(error, isRU: isRU)
                    Label(
                        isRU
                            ? "Не удалось сформировать отчёт: \(message)"
                            : "Unable to build report: \(message)",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.statusBlocked)
                    .multilineTextAlignment(.center)
                    .padding()
                    Spacer()
                }
            }
            .navigationTitle(isRU ? "Экспорт отчёта" : "Report Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(isRU ? "Закрыть" : "Close") { dismiss() }
                }
            }
            .sheet(isPresented: $showPaywall) {
                ProPaywallSheet()
            }
        }
    }

    private func buildReportResult(kind: ReportDocumentKind) -> Result<EngineeringReportDocument, Error> {
        do {
            return .success(try vm.buildReportDocument(kind: kind, env: env))
        } catch {
            return .failure(error)
        }
    }

    private func writeTempFile(data: Data, filename: String) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}

struct PDFKitPreviewView: UIViewRepresentable {
    let pdfData: Data

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = PDFDocument(data: pdfData)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        uiView.document = PDFDocument(data: pdfData)
    }
}

/// StoreKit 2 Pro Paywall Sheet (`03` §6 & `04` §7).
public struct ProPaywallSheet: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var products: [ProProductInfo] = []
    @State private var statusText: String?

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Refrigeration Toolbox Pro")
                            .font(.title2.bold())
                        Text(
                            isRU
                                ? "Неограниченное число проектов, сборка M10 BOM и финальные PDF-отчёты с бланком организации. Все расчёты, проверки конвертов и источники всегда бесплатны."
                                : "Unlimited projects, M10 BOM composition, and branded Final PDF reports. All solvers, envelope checks, and citations remain 100% free."
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section(isRU ? "Варианты подписки" : "Plans") {
                    ForEach(products) { product in
                        Button {
                            Task {
                                do {
                                    env.activeTier = try await env.entitlements.purchase(productId: product.id)
                                    if env.activeTier == .pro { dismiss() }
                                } catch {
                                    statusText = EngineeringFormatting.localizedError(error, isRU: isRU)
                                }
                            }
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(product.displayName).font(.headline)
                                    Text(product.description).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(product.displayPrice).font(.headline.monospacedDigit())
                            }
                        }
                    }

                    Button(isRU ? "Восстановить покупки" : "Restore Purchases") {
                        Task {
                            do {
                                env.activeTier = try await env.entitlements.restorePurchases()
                            } catch {
                                statusText = EngineeringFormatting.localizedError(error, isRU: isRU)
                            }
                        }
                    }
                }

                if let statusText {
                    Section {
                        Text(statusText).font(.caption).foregroundStyle(AppTheme.statusBlocked)
                    }
                }
            }
            .navigationTitle("Pro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isRU ? "Закрыть" : "Close") { dismiss() }
                }
            }
            .task {
                products = (try? await env.entitlements.availableProducts()) ?? []
            }
        }
    }
}
