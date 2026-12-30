import CalculationCore
import CanonicalCoding
import CatalogUpdate
import CoreUnits
import EquipmentDatabase
import Foundation
import ProjectStore
import ReportEngine
import ThermoEngine

private func stderr(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

private func parseDataDir(from args: inout [String]) -> URL {
    if let idx = args.firstIndex(of: "--data-dir"), idx + 1 < args.count {
        let path = args[idx + 1]
        args.remove(at: idx + 1)
        args.remove(at: idx)
        return URL(fileURLWithPath: path, isDirectory: true)
    }
    return URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        .appendingPathComponent("data/verified", isDirectory: true)
}

private func printUsage() {
    print("""
    RefrigerationCLI — Offline Engineering CLI (Refrigeration Toolbox)

    Usage:
      RefrigerationCLI [--data-dir <path>] pt <refrigerant> <temp_C>
      RefrigerationCLI [--data-dir <path>] psychro <T_dry_C> <RH_percent>
      RefrigerationCLI [--data-dir <path>] sh-sc <refrigerant> <P_suc_bar_a> <T_suc_C> <P_liq_bar_a> <T_liq_C>
      RefrigerationCLI [--data-dir <path>] condensation <T_amb_C> <RH_percent> <T_surf_C>
      RefrigerationCLI [--data-dir <path>] flash-gas <refrigerant> <P_cond_bar_a> <T_liq_C> <rho_kg_m3> <dP_fric_kPa> <rise_m>
      RefrigerationCLI [--data-dir <path>] oil-return <horizontal|vertical_riser> <m_dot_kg_s> <rho_kg_m3> <ID_mm> <v_min_m_s>
      RefrigerationCLI [--data-dir <path>] heat-recovery <m_dot_kg_s> <h_in_kJ_kg> <h_out_kJ_kg> <T_ref_in_C> <eff_pct> <T_w_in_C> <T_w_out_C> <cp_w_kJ_kgK>
      RefrigerationCLI [--data-dir <path>] tariff <avg_kW> <duty_pct> <rate_rub_kwh> [days_per_year]
      RefrigerationCLI [--data-dir <path>] defrost <electric|hotGas|offCycle> <power_kW> <cycles_per_day> <cycle_min> <drain_loss_fraction>
      RefrigerationCLI [--data-dir <path>] pull-down <mass_kg> <cp_kJ_kgK> <T_init_C> <T_target_C> <Q_evap_kW> <Q_base_kW>
      RefrigerationCLI [--data-dir <path>] size-pipe <refrigerant> <suction|discharge|liquid> <T_sat_C> <mass_flow_kg_s>
      RefrigerationCLI [--data-dir <path>] catalog-stats
      RefrigerationCLI [--data-dir <path>] compare-scenarios [--out <dir>]
      RefrigerationCLI [--data-dir <path>] demo-report <out_dir>
    """)
}

private func runPT(dataDir: URL, refrigerantCode: String, tempStr: String) throws -> Int32 {
    guard let ref = Refrigerant(rawValue: refrigerantCode) else {
        let supported = Refrigerant.allCases.map(\.rawValue).joined(separator: ", ")
        stderr("Error: unsupported refrigerant '\(refrigerantCode)'. Supported: \(supported)")
        return 1
    }
    guard let tempC = Double(tempStr), tempC.isFinite else {
        stderr("Error: invalid temperature '\(tempStr)'.")
        return 1
    }

    let thermo = try TabulatedCoolPropBackend(
        fileURL: dataDir.appendingPathComponent("thermo_saturation_tables_v1.json")
    )
    let res = M11RefrigerantPTCalculator().calculate(
        input: M11Input(
            mode: .fast,
            refrigerant: ref,
            operation: .pressureFromTemperature(
                temperature: try Temperature.celsius(tempC),
                reference: .dewPoint,
                atmosphericReference: .standardSeaLevel
            )
        ),
        thermo: thermo
    )

    guard res.isValid, let sat = res.output?.saturationPoint else {
        stderr("BLOCKED: \(res.blockers.map(\.message).joined(separator: "; "))")
        return 2
    }

    let pAbs = sat.pressureAbs
    let pGauge = sat.pressureGauge
    print("Refrigerant : \(ref.rawValue) (backend: \(thermo.backendIdentifier))")
    print(String(format: "T_bubble    : %.2f °C (%.2f K)", sat.bubbleTemp.value(in: .celsius), sat.bubbleTemp.value(in: .kelvin)))
    print(String(format: "T_dew       : %.2f °C (%.2f K)", sat.dewTemp.value(in: .celsius), sat.dewTemp.value(in: .kelvin)))
    print(String(format: "Glide       : %.2f ΔK", sat.glide.value(in: .kelvinDelta)))
    print(String(format: "P_abs       : %.4f bar(a) (%.1f kPa(a))", pAbs.value(in: .bar), pAbs.value(in: .kilopascal)))
    print(String(format: "P_gauge     : %.4f bar(g) (Patm = 1.01325 bar(a))", pGauge.value(in: .bar)))
    return 0
}

private func runPsychro(dryBulbStr: String, rhStr: String) throws -> Int32 {
    guard let dryBulbC = Double(dryBulbStr), dryBulbC.isFinite else {
        stderr("Error: invalid dry-bulb temperature '\(dryBulbStr)'.")
        return 1
    }
    guard let rhPct = Double(rhStr), rhPct.isFinite else {
        stderr("Error: invalid relative humidity '\(rhStr)'.")
        return 1
    }

    let res = PsychrometricsCalculator().calculate(
        input: PsychrometricsInput(
            mode: .fast,
            dryBulbTemp: try Temperature.celsius(dryBulbC),
            relativeHumidity: try Percentage(percent: rhPct),
            atmosphericReference: .standardSeaLevel
        )
    )
    guard res.isValid, let out = res.output else {
        stderr("BLOCKED: \(res.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; "))")
        return 2
    }

    print(String(format: "Dry-bulb   : %.2f °C | RH: %.1f %% | Patm: 1.01325 bar(a)", dryBulbC, rhPct))
    print(String(format: "T_dew      : %.2f °C", out.dewPointTemp.value(in: .celsius)))
    print(String(format: "T_wb       : %.2f °C", out.wetBulbTemp.value(in: .celsius)))
    print(String(format: "W          : %.3f g/kg_da", out.humidityRatio.rawRatio * 1000.0))
    print(String(format: "h          : %.2f kJ/kg_da", out.specificEnthalpy.value(in: .kilojoulePerKg)))
    print(String(format: "rho        : %.4f kg/m³", out.moistAirDensity.value(in: .kgPerCubicMeter)))
    print("Source     : \(PsychrometricsCalculator.sourceCitation.documentCode) (\(PsychrometricsCalculator.sourceCitation.sourceId))")
    return 0
}

private func runSizePipe(
    dataDir: URL,
    refrigerantCode: String,
    roleStr: String,
    tSatStr: String,
    massFlowStr: String
) throws -> Int32 {
    guard let ref = Refrigerant(rawValue: refrigerantCode) else {
        let supported = Refrigerant.allCases.map(\.rawValue).joined(separator: ", ")
        stderr("Error: unsupported refrigerant '\(refrigerantCode)'. Supported: \(supported)")
        return 1
    }
    guard let role = M05LineRole(rawValue: roleStr.lowercased()) else {
        stderr("Error: invalid line role '\(roleStr)'. Supported: suction, discharge, liquid")
        return 1
    }
    guard let tSatC = Double(tSatStr), tSatC.isFinite else {
        stderr("Error: invalid saturation temperature '\(tSatStr)'.")
        return 1
    }
    guard let mDotKgS = Double(massFlowStr), mDotKgS.isFinite, mDotKgS > 0.0 else {
        stderr("Error: invalid mass flow '\(massFlowStr)'. Must be a finite positive number (kg/s).")
        return 1
    }

    let thermo = try TabulatedCoolPropBackend(
        fileURL: dataDir.appendingPathComponent("thermo_saturation_tables_v1.json")
    )

    let evapC: Double
    let condC: Double
    switch role {
    case .suction:
        evapC = tSatC
        condC = max(tSatC + 40.0, 35.0)
    case .discharge, .liquid:
        condC = tSatC
        evapC = min(tSatC - 40.0, -10.0)
    }

    let cycleRes = M01CycleCalculator.calculate(
        input: M01CycleInput(
            mode: .fast,
            refrigerant: ref,
            evaporationSpec: .temperature(try Temperature.celsius(evapC), reference: .dewPoint),
            condensationSpec: .temperature(try Temperature.celsius(condC), reference: .dewPoint),
            usefulSuperheat: try TemperatureDelta.kelvinDelta(7.0),
            subcooling: try TemperatureDelta.kelvinDelta(3.0)
        ),
        thermo: thermo
    )
    guard cycleRes.isValid, let cycle = cycleRes.output else {
        stderr("BLOCKED (cycle): \(cycleRes.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; "))")
        return 2
    }

    let res = PipeSizingAdvisor.recommendStandardCopperPipe(
        request: PipeSizingRequest(
            mode: .fast,
            refrigerant: ref,
            role: role,
            massFlow: try MassFlow(value: mDotKgS, unit: .kgPerSecond),
            suctionState: cycle.compressorSuctionState,
            dischargeState: cycle.actualDischargeState,
            liquidState: cycle.condenserOutletState,
            straightLength: try Length(value: 10.0, unit: .meter),
            verticalLift: try Length(value: 0.0, unit: .meter)
        ),
        thermo: thermo
    )
    guard res.isValid, let out = res.output else {
        stderr("BLOCKED: \(res.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; "))")
        return 2
    }

    let sz = out.recommendedSize
    let ev = out.recommendedEvaluation
    print("Refrigerant : \(ref.rawValue) | Role: \(role.rawValue) | T_sat: \(String(format: "%.1f", tSatC)) °C dew | m_dot: \(String(format: "%.4f", mDotKgS)) kg/s")
    print("Backend     : \(thermo.backendIdentifier) | Eq. Length: 10.0 m | Vertical Lift: 0.0 m")
    print(String(format: "Recommended : %@ (OD %.2f mm × %.2f mm, ID %.2f mm)", sz.nominalInch, sz.outerDiameter.value(in: .millimeter), sz.wallThickness.value(in: .millimeter), sz.innerDiameter.value(in: .millimeter)))
    if let vFull = ev.velocityFullLoad {
        print(String(format: "Velocity    : %.2f m/s (full load)", vFull.value(in: .metersPerSecond)))
    }
    if let dp = ev.pressureDrop {
        print(String(format: "Pressure ΔP : %.2f kPa", dp.value(in: .kilopascal)))
    }
    if let dT = ev.equivalentSatTempDrop {
        print(String(format: "Sat Temp ΔT : %.3f ΔK", dT.value(in: .kelvinDelta)))
    }
    print("Oil Return  : \(ev.oilReturnStatus.rawValue)")
    print("Source      : \(sz.sourceCitation.documentCode) (\(sz.sourceCitation.sourceId))")
    return 0
}

private func runCatalogStats(dataDir: URL) throws -> Int32 {
    let catalog = try VerifiedCatalogJSONLoader().loadBundle(fromVerifiedDirectory: dataDir)
    let fluids = try SecondaryFluidCatalogLoader(
        fileURL: dataDir.appendingPathComponent("secondary_fluids_coolprop_v1.json")
    )
    let sp131 = try NormativeReferenceLoaders.loadRFClimateStations(
        from: dataDir.appendingPathComponent("rf_sp131_climate_stations_v1.json")
    )
    let foods = try NormativeReferenceLoaders.loadFoodThermalProperties(
        from: dataDir.appendingPathComponent("food_thermal_properties_v1.json")
    )
    let pue7 = try NormativeReferenceLoaders.loadPUE7CopperCables(
        from: dataDir.appendingPathComponent("rf_pue7_copper_cables_v1.json")
    )
    let manifestData = try Data(contentsOf: dataDir.appendingPathComponent("catalog_manifest_v1.json"))
    let manifest = try JSONDecoder().decode(CatalogBundleManifest.self, from: manifestData)

    print("Catalog Version : \(manifest.catalogVersion) (channel: \(manifest.channel))")
    print("Manifest SHA-256: \(manifest.file.sha256)")
    print("BITZER ECOLINE  : \(catalog.ecolineV1Compressors.count) v1 models (\(catalog.ecolineOutOfScopeExcluded) out-of-scope excluded)")
    print("BITZER Screw    : \(catalog.screwV1Compressors.count) v1 models")
    print("BITZER R410A    : \(catalog.r410aRatingGrid.count) rating grid points")
    print("Secondary Fluids: \(fluids.tables.count) fluids / \(fluids.tables.reduce(0) { $0 + $1.points.count }) points (CoolProp \(fluids.coolpropVersion) \(fluids.backend))")
    print("RF Climate      : \(sp131.stations.count) stations (\(sp131.header.verificationStatus))")
    print("ASHRAE Foods    : \(foods.products.count) products (\(foods.header.verificationStatus))")
    print("PUE-7 Cables    : \(pue7.cables.count) cross-sections (\(pue7.header.verificationStatus))")
    return 0
}

private func runCompareScenarios(dataDir: URL, outDirPath: String?) throws -> Int32 {
    let thermo = try TabulatedCoolPropBackend(
        fileURL: dataDir.appendingPathComponent("thermo_saturation_tables_v1.json")
    )
    let q0 = try ThermalPower.kW(10.0)
    let t0 = try Temperature.celsius(-10.0)
    let tc = try Temperature.celsius(42.0)
    let sh = try TemperatureDelta.kelvinDelta(7.0)
    let sc = try TemperatureDelta.kelvinDelta(3.0)
    let etaS = try Percentage(percent: 70.0)
    let etaEM = try Percentage(percent: 90.0)

    func makeSnapshot(ref: Refrigerant, id: String, name: String) throws -> PlantScenarioSnapshot {
        let res = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: ref,
                evaporationSpec: .temperature(t0, reference: .dewPoint),
                condensationSpec: .temperature(tc, reference: .dewPoint),
                usefulSuperheat: sh,
                subcooling: sc,
                targetCoolingCapacity: q0,
                isentropicEfficiency: etaS,
                electromechanicalEfficiency: etaEM
            ),
            thermo: thermo
        )
        guard res.isValid, let out = res.output,
              let pEl = out.electricalPowerInput,
              let copEff = out.copEffective
        else {
            throw NSError(domain: "RefrigerationCLI", code: 2, userInfo: [NSLocalizedDescriptionKey: "M01 failed for \(ref.rawValue)"])
        }
        return PlantScenarioSnapshot(
            id: id,
            name: name,
            refrigerant: ref,
            coolingCapacity: q0,
            electricalPower: pEl,
            cop: copEff,
            sources: res.trace.sources
        )
    }

    let baseline = try makeSnapshot(ref: .R404A, id: "base-r404a", name: "Baseline R404A")
    let alt448 = try makeSnapshot(ref: .R448A, id: "alt-r448a", name: "Retrofit R448A")
    let alt290 = try makeSnapshot(ref: .R290, id: "alt-r290", name: "Natural R290")

    let cmp = PlantScenarioComparator().compare(baseline: baseline, alternatives: [alt448, alt290])
    guard cmp.isValid, let out = cmp.output else {
        stderr("BLOCKED: \(cmp.blockers.map(\.message).joined(separator: "; "))")
        return 2
    }

    print("Scenario Comparison (Q0=10.0 kW, To=-10 °C dew, Tc=+42 °C dew, SH=7 K, SC=3 K)")
    print(String(format: "Baseline : %@ | COP_eff=%.3f | P_el=%.3f kW", baseline.refrigerant.rawValue, baseline.cop.rawValue, baseline.electricalPower.value(in: .kilowatt)))
    for alt in out.rankedAlternatives {
        let dP = alt.electricalPowerSavings?.value(in: .kilowatt) ?? 0.0
        print(String(
            format: "#%d %@ | ΔCOP=%+.3f (%+.1f%%) | ΔP_el_savings=%+.3f kW",
            alt.rank,
            alt.refrigerant.rawValue,
            alt.copDelta.rawRatio,
            alt.copChangePercent.rawRatio,
            dP
        ))
    }

    if let outDirPath {
        let outDir = URL(fileURLWithPath: outDirPath, isDirectory: true)
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let htmlURL = outDir.appendingPathComponent("demo_scenario_comparison.html")
        let csvURL = outDir.appendingPathComponent("demo_scenario_comparison.csv")
        try ScenarioComparisonHTMLExporter.export(cmp, language: .ru).write(to: htmlURL)
        try ScenarioComparisonCSVExporter.export(cmp, dialect: .excelRU).write(to: csvURL)
        print("Exported scenario comparison:")
        print("  HTML: \(htmlURL.path)")
        print("  CSV : \(csvURL.path)")
    }
    return 0
}

private func runSHSC(
    dataDir: URL,
    refrigerantCode: String,
    pSucStr: String,
    tSucStr: String,
    pLiqStr: String,
    tLiqStr: String
) throws -> Int32 {
    guard let ref = Refrigerant(rawValue: refrigerantCode) else {
        let supported = Refrigerant.allCases.map(\.rawValue).joined(separator: ", ")
        stderr("Error: unsupported refrigerant '\(refrigerantCode)'. Supported: \(supported)")
        return 1
    }
    guard let pSuc = Double(pSucStr), pSuc.isFinite,
          let tSuc = Double(tSucStr), tSuc.isFinite,
          let pLiq = Double(pLiqStr), pLiq.isFinite,
          let tLiq = Double(tLiqStr), tLiq.isFinite else {
        stderr("Error: invalid numeric arguments for sh-sc.")
        return 1
    }

    let thermo = try TabulatedCoolPropBackend(
        fileURL: dataDir.appendingPathComponent("thermo_saturation_tables_v1.json")
    )
    let res = SuperheatSubcoolingAdvisor().diagnose(
        input: SuperheatSubcoolingInput(
            mode: .detailed,
            refrigerant: ref,
            suctionPressure: try AbsolutePressure(value: pSuc, unit: .bar),
            suctionLineTemp: try Temperature.celsius(tSuc),
            liquidPressure: try AbsolutePressure(value: pLiq, unit: .bar),
            liquidLineTemp: try Temperature.celsius(tLiq)
        ),
        thermo: thermo
    )
    guard res.isValid, let out = res.output else {
        stderr("BLOCKED: \(res.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; "))")
        return 2
    }
    print("Refrigerant : \(ref.rawValue) (backend: \(thermo.backendIdentifier))")
    print(String(format: "T_evap_dew  : %.2f °C", out.evaporatingDewTemp.value(in: .celsius)))
    print(String(format: "T_cond_bub  : %.2f °C", out.condensingBubbleTemp.value(in: .celsius)))
    print(String(format: "Superheat   : %.2f ΔK", out.superheat.value(in: .kelvinDelta)))
    print(String(format: "Subcooling  : %.2f ΔK", out.subcooling.value(in: .kelvinDelta)))
    print("Primary     : \(out.primaryState.rawValue)")
    print("Findings    : \(out.findings.map(\.rawValue).joined(separator: ", "))")
    return 0
}

private func runCondensation(tAmbStr: String, rhStr: String, tSurfStr: String) throws -> Int32 {
    guard let tAmb = Double(tAmbStr), tAmb.isFinite,
          let rh = Double(rhStr), rh.isFinite,
          let tSurf = Double(tSurfStr), tSurf.isFinite else {
        stderr("Error: invalid numeric arguments for condensation.")
        return 1
    }
    let res = MoistureCondensationChecker().check(
        input: MoistureCondensationInput(
            mode: .fast,
            ambientDryBulbTemp: try Temperature.celsius(tAmb),
            ambientRelativeHumidity: try Percentage(percent: rh),
            surfaceTemp: try Temperature.celsius(tSurf),
            atmosphericReference: .standardSeaLevel
        )
    )
    guard res.isValid, let out = res.output else {
        stderr("BLOCKED: \(res.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; "))")
        return 2
    }
    print(String(format: "T_dew       : %.2f °C", out.dewPointTemp.value(in: .celsius)))
    print(String(format: "T_surface   : %.2f °C", out.surfaceTemp.value(in: .celsius)))
    print(String(format: "Margin      : %.2f ΔK", out.marginAboveDewPoint.value(in: .kelvinDelta)))
    print("Condensing  : \(out.isCondensing)")
    print("Frosting    : \(out.isFrosting)")
    return 0
}

private func runFlashGas(
    dataDir: URL,
    refrigerantCode: String,
    pCondStr: String,
    tLiqStr: String,
    rhoStr: String,
    dpFricStr: String,
    riseStr: String
) throws -> Int32 {
    guard let ref = Refrigerant(rawValue: refrigerantCode) else {
        let supported = Refrigerant.allCases.map(\.rawValue).joined(separator: ", ")
        stderr("Error: unsupported refrigerant '\(refrigerantCode)'. Supported: \(supported)")
        return 1
    }
    guard let pCond = Double(pCondStr), pCond.isFinite,
          let tLiq = Double(tLiqStr), tLiq.isFinite,
          let rho = Double(rhoStr), rho.isFinite,
          let dpFric = Double(dpFricStr), dpFric.isFinite,
          let rise = Double(riseStr), rise.isFinite else {
        stderr("Error: invalid numeric arguments for flash-gas.")
        return 1
    }
    let thermo = try TabulatedCoolPropBackend(
        fileURL: dataDir.appendingPathComponent("thermo_saturation_tables_v1.json")
    )
    let res = LiquidLineFlashGasChecker().check(
        input: LiquidLineFlashGasInput(
            mode: .detailed,
            refrigerant: ref,
            condenserOutletPressure: try AbsolutePressure(value: pCond, unit: .bar),
            liquidTempAtValve: try Temperature.celsius(tLiq),
            liquidDensity: try Density(value: rho, unit: .kgPerCubicMeter),
            frictionPressureDrop: try PressureDelta(value: dpFric, unit: .kilopascal),
            verticalRise: try Length(value: rise, unit: .meter),
            atmosphericReference: .standardSeaLevel
        ),
        thermo: thermo
    )
    guard res.isValid, let out = res.output else {
        stderr("BLOCKED: \(res.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; "))")
        return 2
    }
    print("Refrigerant : \(ref.rawValue) (backend: \(thermo.backendIdentifier))")
    print(String(format: "dP_static   : %.2f kPa", out.staticHeadPressureDrop.value(in: .kilopascal)))
    print(String(format: "P_valve     : %.3f bar(a)", out.valveInletPressure.value(in: .bar)))
    print(String(format: "T_bubble    : %.2f °C", out.bubbleTempAtValve.value(in: .celsius)))
    print(String(format: "SC_margin   : %.2f ΔK", out.subcoolingMarginAtValve.value(in: .kelvinDelta)))
    print("FlashGas    : \(out.hasFlashGas)")
    return 0
}

private func runOilReturn(
    orientationStr: String,
    mDotStr: String,
    rhoStr: String,
    idMmStr: String,
    vMinStr: String
) throws -> Int32 {
    guard let orientation = SuctionLineOrientation(rawValue: orientationStr) else {
        stderr("Error: invalid orientation '\(orientationStr)'. Use horizontal or vertical_riser.")
        return 1
    }
    guard let mDot = Double(mDotStr), mDot.isFinite,
          let rho = Double(rhoStr), rho.isFinite,
          let idMm = Double(idMmStr), idMm.isFinite,
          let vMin = Double(vMinStr), vMin.isFinite else {
        stderr("Error: invalid numeric arguments for oil-return.")
        return 1
    }
    let res = OilReturnVelocityChecker().check(
        input: OilReturnVelocityInput(
            mode: .detailed,
            orientation: orientation,
            massFlow: try MassFlow(value: mDot, unit: .kgPerSecond),
            vaporDensity: try Density(value: rho, unit: .kgPerCubicMeter),
            innerDiameter: try Length(value: idMm, unit: .millimeter),
            minRequiredVelocity: try Velocity(value: vMin, unit: .metersPerSecond)
        )
    )
    guard res.isValid, let out = res.output else {
        stderr("BLOCKED: \(res.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; "))")
        return 2
    }
    print("Orientation : \(out.orientation.rawValue)")
    print(String(format: "Velocity    : %.2f m/s (min: %.2f m/s)", out.vaporVelocity.value(in: .metersPerSecond), out.minRequiredVelocity.value(in: .metersPerSecond)))
    print("OilReturnOK : \(out.meetsOilReturnCriterion)")
    return 0
}

private func runHeatRecovery(
    mDotStr: String,
    hInStr: String,
    hOutStr: String,
    tRefInStr: String,
    effPctStr: String,
    tWInStr: String,
    tWOutStr: String,
    cpWStr: String
) throws -> Int32 {
    guard let mDot = Double(mDotStr), mDot.isFinite,
          let hIn = Double(hInStr), hIn.isFinite,
          let hOut = Double(hOutStr), hOut.isFinite,
          let tRefIn = Double(tRefInStr), tRefIn.isFinite,
          let effPct = Double(effPctStr), effPct.isFinite,
          let tWIn = Double(tWInStr), tWIn.isFinite,
          let tWOut = Double(tWOutStr), tWOut.isFinite,
          let cpW = Double(cpWStr), cpW.isFinite else {
        stderr("Error: invalid numeric arguments for heat-recovery.")
        return 1
    }
    let res = HeatRecoveryEstimator().estimate(
        input: HeatRecoveryInput(
            mode: .detailed,
            refrigerantMassFlow: try MassFlow(value: mDot, unit: .kgPerSecond),
            refrigerantInletEnthalpy: try Enthalpy(value: hIn, unit: .kilojoulePerKg),
            refrigerantOutletEnthalpy: try Enthalpy(value: hOut, unit: .kilojoulePerKg),
            refrigerantInletTemp: try Temperature.celsius(tRefIn),
            recoveryEfficiency: try Percentage(percent: effPct),
            waterInletTemp: try Temperature.celsius(tWIn),
            waterOutletTemp: try Temperature.celsius(tWOut),
            waterSpecificHeat: try SpecificHeatCapacity(value: cpW, unit: .kilojoulePerKgK)
        )
    )
    guard res.isValid, let out = res.output else {
        stderr("BLOCKED: \(res.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; "))")
        return 2
    }
    print(String(format: "Q_available : %.2f kW", out.availableRefrigerantHeat.value(in: .kilowatt)))
    print(String(format: "Q_recovered : %.2f kW", out.recoveredThermalPower.value(in: .kilowatt)))
    print(String(format: "m_dot_water : %.4f kg/s", out.waterMassFlow.value(in: .kgPerSecond)))
    print(String(format: "Approach    : %.2f ΔK", out.hotEndApproach.value(in: .kelvinDelta)))
    return 0
}

private func runTariff(
    avgKWStr: String,
    dutyPctStr: String,
    rateStr: String,
    daysStr: String?
) throws -> Int32 {
    guard let avgKW = Double(avgKWStr), avgKW.isFinite,
          let dutyPct = Double(dutyPctStr), dutyPct.isFinite,
          let rate = Double(rateStr), rate.isFinite else {
        stderr("Error: invalid numeric arguments for tariff.")
        return 1
    }
    let days = daysStr.flatMap { Int($0) } ?? 365
    let zone = TariffZoneSpec(
        kind: .single,
        label: "Single Zone (24 h)",
        hoursPerDay: try TimeDuration.hours(24.0),
        rate: try EnergyCostRate(perKWh: rate, currency: .rub)
    )
    let res = EnergyTariffEstimator().estimate(
        input: EnergyTariffInput(
            mode: .detailed,
            scheme: .singleZone,
            averageElectricalPower: try ElectricalPower.kW(avgKW),
            dutyCycle: try Percentage(percent: dutyPct),
            zones: [zone],
            daysPerYear: days
        )
    )
    guard res.isValid, let out = res.output else {
        stderr("BLOCKED: \(res.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; "))")
        return 2
    }
    print(String(format: "DailyEnergy : %.2f kWh", out.totalDailyEnergy.value(in: .kilowattHour)))
    print(String(format: "AnnualEnergy: %.1f kWh/yr", out.totalAnnualEnergy.value(in: .kilowattHour)))
    print(String(format: "DailyCost   : %.2f %@", out.totalDailyCost.amount, out.currency.rawValue))
    print(String(format: "AnnualCost  : %.2f %@", out.totalAnnualCost.amount, out.currency.rawValue))
    return 0
}

private func runDefrost(
    methodStr: String,
    powerKWStr: String,
    cyclesStr: String,
    cycleMinStr: String,
    drainLossStr: String
) throws -> Int32 {
    guard let method = DefrostMethodKind(rawValue: methodStr) else {
        stderr("Error: invalid defrost method '\(methodStr)'. Use electric, hotGas, or offCycle.")
        return 1
    }
    guard let powerKW = Double(powerKWStr), powerKW.isFinite,
          let cycles = Int(cyclesStr),
          let cycleMin = Double(cycleMinStr), cycleMin.isFinite,
          let drainLoss = Double(drainLossStr), drainLoss.isFinite else {
        stderr("Error: invalid numeric arguments for defrost.")
        return 1
    }
    let res = DefrostEnergyEstimator().estimate(
        input: DefrostEnergyInput(
            mode: .detailed,
            method: method,
            defrostPower: try ElectricalPower.kW(powerKW),
            cyclesPerDay: cycles,
            cycleDuration: try TimeDuration(value: cycleMin, unit: .minute),
            drainLossFraction: try DimensionlessRatio(rawRatio: drainLoss)
        )
    )
    guard res.isValid, let out = res.output else {
        stderr("BLOCKED: \(res.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; "))")
        return 2
    }
    print("Method      : \(out.method.rawValue)")
    print(String(format: "TotalDur    : %.1f min/day", out.totalDailyDuration.value(in: .minute)))
    print(String(format: "DailyEnergy : %.2f kWh/day", out.dailyElectricalEnergy.value(in: .kilowattHour)))
    print(String(format: "AvgRoomLoad : %.3f kW", out.equivalentAverageCoolingLoad.value(in: .kilowatt)))
    return 0
}

private func runPullDown(
    massKgStr: String,
    cpStr: String,
    tInitStr: String,
    tTargetStr: String,
    qEvapStr: String,
    qBaseStr: String
) throws -> Int32 {
    guard let massKg = Double(massKgStr), massKg.isFinite,
          let cp = Double(cpStr), cp.isFinite,
          let tInit = Double(tInitStr), tInit.isFinite,
          let tTarget = Double(tTargetStr), tTarget.isFinite,
          let qEvap = Double(qEvapStr), qEvap.isFinite,
          let qBase = Double(qBaseStr), qBase.isFinite else {
        stderr("Error: invalid numeric arguments for pull-down.")
        return 1
    }
    let res = ColdRoomPullDownTimeEstimator().estimate(
        input: ColdRoomPullDownInput(
            mode: .detailed,
            productMass: try Mass.kg(massKg),
            productSpecificHeat: try SpecificHeatCapacity(value: cp, unit: .kilojoulePerKgK),
            initialTemp: try Temperature.celsius(tInit),
            targetTemp: try Temperature.celsius(tTarget),
            evaporatorCapacity: try ThermalPower.kW(qEvap),
            baseHeatLoad: try ThermalPower.kW(qBase)
        )
    )
    guard res.isValid, let out = res.output else {
        stderr("BLOCKED: \(res.blockers.map { "[\($0.code)] \($0.message)" }.joined(separator: "; "))")
        return 2
    }
    print(String(format: "NetCooling  : %.2f kW", out.netCoolingPower.value(in: .kilowatt)))
    print(String(format: "SpecEnergy  : %.2f kJ/kg", out.specificSensibleEnergy.value(in: .kilojoulePerKg)))
    print(String(format: "TempDrop    : %.2f ΔK", out.temperatureDrop.value(in: .kelvinDelta)))
    print(String(format: "Duration    : %.2f h", out.pullDownDuration.value(in: .hour)))
    return 0
}

private func runDemoReport(dataDir: URL, outDirPath: String) throws -> Int32 {
    let outDir = URL(fileURLWithPath: outDirPath, isDirectory: true)
    try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

    let thermo = try TabulatedCoolPropBackend(
        fileURL: dataDir.appendingPathComponent("thermo_saturation_tables_v1.json")
    )
    let manifestData = try Data(contentsOf: dataDir.appendingPathComponent("catalog_manifest_v1.json"))
    let manifest = try JSONDecoder().decode(CatalogBundleManifest.self, from: manifestData)

    let req = PlantWorkflowRequest(
        mode: .fast,
        projectId: "cli-demo-r448a",
        projectName: "R448A Demo Cold Store",
        language: .ru,
        refrigerant: .R448A,
        evaporatingTemp: try Temperature.celsius(-10.0),
        condensingTemp: try Temperature.celsius(42.0),
        tempReference: .dewPoint,
        usefulSuperheat: try TemperatureDelta.kelvinDelta(7.0),
        subcooling: try TemperatureDelta.kelvinDelta(3.0),
        isentropicEfficiency: try Percentage(percent: 70.0),
        electromechanicalEfficiency: try Percentage(percent: 90.0),
        atmosphericReference: .standardSeaLevel,
        coldRoomInput: M02ColdRoomInput(
            mode: .fast,
            length: try Length(value: 6.0, unit: .meter),
            width: try Length(value: 5.0, unit: .meter),
            height: try Length(value: 3.6, unit: .meter),
            chamberAirTemp: try Temperature.celsius(2.0),
            chamberRelativeHumidity: try Percentage(percent: 85.0),
            ambientTemp: try Temperature.celsius(32.0),
            ambientRelativeHumidity: try Percentage(percent: 55.0),
            insulationThickness: try Length(value: 100.0, unit: .millimeter),
            productDailyTurnover: try Mass(value: 3000.0, unit: .kilogram),
            storedProductMass: try Mass(value: 15_000.0, unit: .kilogram),
            productIncomingTemp: try Temperature.celsius(8.0),
            productTargetTemp: try Temperature.celsius(2.0),
            productSpec: ProductThermalSpec(
                name: "Chilled Meat",
                specificHeatAboveFreezing: try SpecificHeatCapacity(value: 3.23, unit: .kilojoulePerKgK),
                sourceId: "ashrae-food-t3"
            ),
            lightingPower: try ElectricalPower.watt(240.0),
            evaporatorFanPower: try ElectricalPower.watt(210.0)
        ),
        condenserFluid: M04SecondaryFluidSpec(
            inletTemp: try Temperature.celsius(25.0),
            outletTemp: try Temperature.celsius(34.0)
        ),
        condenserCleanOverallU: try HeatTransferCoeff.wPerM2K(600.0),
        vesselsSpec: PlantVesselsSpec(maxDesignTemp: try Temperature.celsius(50.0)),
        chargeComponentVolumes: PlantComponentVolumes(
            evaporatorVolume: try Volume(value: 5.0, unit: .liter),
            condenserVolume: try Volume(value: 6.0, unit: .liter),
            receiverVolume: try Volume(value: 8.0, unit: .liter),
            liquidLineVolume: try Volume(value: 0.8, unit: .liter),
            suctionLineVolume: try Volume(value: 1.5, unit: .liter)
        )
    )

    let plant = PlantWorkflowOrchestrator().execute(request: req, thermo: thermo)
    guard plant.isValid, let m01Res = plant.m01Cycle, let m01Out = m01Res.output else {
        stderr("BLOCKED at \(plant.blockedStage?.rawValue ?? "unknown"): \(plant.blockers.map(\.message).joined(separator: "; "))")
        return 2
    }

    let dome = try PHCurveGenerator.generateDome(refrigerant: .R448A, thermo: thermo, sampleCount: 36)
    let phSVG = try PHDiagramSVGExporter.render(dome: dome, cycle: m01Out, atmosphericReference: .standardSeaLevel)

    var sections: [ReportSourceSection] = []
    if let r = plant.m02ColdRoom { sections.append(try ReportSectionAdapter.adaptM02(r, runId: "cli-m02")) }
    sections.append(try ReportSectionAdapter.adaptM01(m01Res, runId: "cli-m01", atmosphericReference: .standardSeaLevel))
    if let r = plant.m04Condenser { sections.append(try ReportSectionAdapter.adaptM04(r, runId: "cli-m04")) }
    if let r = plant.m06Vessels { sections.append(try ReportSectionAdapter.adaptM06(r, runId: "cli-m06")) }
    if let r = plant.m08Charge { sections.append(try ReportSectionAdapter.adaptM08(r, runId: "cli-m08")) }

    let bom = plant.m10Composition?.output?.billOfMaterials ?? []
    let bomSources = Set(bom.compactMap(\.sourceId)).sorted().map { sid in
        ReportSourceEntry(citation: SourceCitation(sourceId: sid, documentCode: sid, version: manifest.catalogVersion))
    }

    let bundle = ReportSourceBundle(
        projectId: req.projectId,
        projectName: req.projectName,
        generatedAtISO: CanonicalTimestamp.format(Date(timeIntervalSince1970: 1_766_440_000)),
        appVersion: "1.0.0",
        coreVersion: "1.0.0",
        catalog: ReportCatalogIdentity(
            catalogVersion: manifest.catalogVersion,
            catalogSHA256: manifest.file.sha256,
            channel: manifest.channel
        ),
        requestedKind: .draft,
        language: .ru,
        sections: sections,
        missingModules: [.m03, .m05, .m07, .m09],
        billOfMaterials: bom,
        additionalSources: bomSources,
        embeddedPHDiagramSVG: phSVG
    )

    let doc = try ReportDocumentBuilder.build(from: bundle)
    let htmlURL = outDir.appendingPathComponent("demo_r448a_report.html")
    let csvURL = outDir.appendingPathComponent("demo_r448a_bom.csv")
    let jsonURL = outDir.appendingPathComponent("demo_r448a_report.json")

    try HTMLReportExporter.export(doc).write(to: htmlURL)
    try CSVBOMExporter.export(items: doc.billOfMaterials, dialect: .excelRU).write(to: csvURL)
    try CanonicalJSONReportExporter.export(doc).write(to: jsonURL)

    print("Demo report generated (documentSHA256: \(doc.integrity.documentSHA256)):")
    print("  HTML: \(htmlURL.path)")
    print("  CSV : \(csvURL.path)")
    print("  JSON: \(jsonURL.path)")
    return 0
}

do {
    var args = Array(CommandLine.arguments.dropFirst())
    let dataDir = parseDataDir(from: &args)
    guard let cmd = args.first else {
        printUsage()
        exit(1)
    }

    let code: Int32
    switch cmd {
    case "pt":
        guard args.count >= 3 else {
            stderr("Usage: RefrigerationCLI pt <refrigerant> <temp_C>")
            exit(1)
        }
        code = try runPT(dataDir: dataDir, refrigerantCode: args[1], tempStr: args[2])
    case "psychro":
        guard args.count >= 3 else {
            stderr("Usage: RefrigerationCLI psychro <T_dry_C> <RH_percent>")
            exit(1)
        }
        code = try runPsychro(dryBulbStr: args[1], rhStr: args[2])
    case "sh-sc":
        guard args.count >= 6 else {
            stderr("Usage: RefrigerationCLI sh-sc <refrigerant> <P_suc_bar_a> <T_suc_C> <P_liq_bar_a> <T_liq_C>")
            exit(1)
        }
        code = try runSHSC(
            dataDir: dataDir,
            refrigerantCode: args[1],
            pSucStr: args[2],
            tSucStr: args[3],
            pLiqStr: args[4],
            tLiqStr: args[5]
        )
    case "condensation":
        guard args.count >= 4 else {
            stderr("Usage: RefrigerationCLI condensation <T_amb_C> <RH_percent> <T_surf_C>")
            exit(1)
        }
        code = try runCondensation(tAmbStr: args[1], rhStr: args[2], tSurfStr: args[3])
    case "flash-gas":
        guard args.count >= 7 else {
            stderr("Usage: RefrigerationCLI flash-gas <refrigerant> <P_cond_bar_a> <T_liq_C> <rho_kg_m3> <dP_fric_kPa> <rise_m>")
            exit(1)
        }
        code = try runFlashGas(
            dataDir: dataDir,
            refrigerantCode: args[1],
            pCondStr: args[2],
            tLiqStr: args[3],
            rhoStr: args[4],
            dpFricStr: args[5],
            riseStr: args[6]
        )
    case "oil-return":
        guard args.count >= 6 else {
            stderr("Usage: RefrigerationCLI oil-return <horizontal|vertical_riser> <m_dot_kg_s> <rho_kg_m3> <ID_mm> <v_min_m_s>")
            exit(1)
        }
        code = try runOilReturn(
            orientationStr: args[1],
            mDotStr: args[2],
            rhoStr: args[3],
            idMmStr: args[4],
            vMinStr: args[5]
        )
    case "heat-recovery":
        guard args.count >= 9 else {
            stderr("Usage: RefrigerationCLI heat-recovery <m_dot_kg_s> <h_in_kJ_kg> <h_out_kJ_kg> <T_ref_in_C> <eff_pct> <T_w_in_C> <T_w_out_C> <cp_w_kJ_kgK>")
            exit(1)
        }
        code = try runHeatRecovery(
            mDotStr: args[1],
            hInStr: args[2],
            hOutStr: args[3],
            tRefInStr: args[4],
            effPctStr: args[5],
            tWInStr: args[6],
            tWOutStr: args[7],
            cpWStr: args[8]
        )
    case "tariff":
        guard args.count >= 4 else {
            stderr("Usage: RefrigerationCLI tariff <avg_kW> <duty_pct> <rate_rub_kwh> [days_per_year]")
            exit(1)
        }
        code = try runTariff(
            avgKWStr: args[1],
            dutyPctStr: args[2],
            rateStr: args[3],
            daysStr: args.count >= 5 ? args[4] : nil
        )
    case "defrost":
        guard args.count >= 6 else {
            stderr("Usage: RefrigerationCLI defrost <electric|hotGas|offCycle> <power_kW> <cycles_per_day> <cycle_min> <drain_loss_fraction>")
            exit(1)
        }
        code = try runDefrost(
            methodStr: args[1],
            powerKWStr: args[2],
            cyclesStr: args[3],
            cycleMinStr: args[4],
            drainLossStr: args[5]
        )
    case "pull-down":
        guard args.count >= 7 else {
            stderr("Usage: RefrigerationCLI pull-down <mass_kg> <cp_kJ_kgK> <T_init_C> <T_target_C> <Q_evap_kW> <Q_base_kW>")
            exit(1)
        }
        code = try runPullDown(
            massKgStr: args[1],
            cpStr: args[2],
            tInitStr: args[3],
            tTargetStr: args[4],
            qEvapStr: args[5],
            qBaseStr: args[6]
        )
    case "size-pipe":
        guard args.count >= 5 else {
            stderr("Usage: RefrigerationCLI size-pipe <refrigerant> <suction|discharge|liquid> <T_sat_C> <mass_flow_kg_s>")
            exit(1)
        }
        code = try runSizePipe(
            dataDir: dataDir,
            refrigerantCode: args[1],
            roleStr: args[2],
            tSatStr: args[3],
            massFlowStr: args[4]
        )
    case "catalog-stats":
        code = try runCatalogStats(dataDir: dataDir)
    case "compare-scenarios":
        var outDirPath: String? = nil
        if let outIdx = args.firstIndex(of: "--out"), outIdx + 1 < args.count {
            outDirPath = args[outIdx + 1]
        }
        code = try runCompareScenarios(dataDir: dataDir, outDirPath: outDirPath)
    case "demo-report":
        guard args.count >= 2 else {
            stderr("Usage: RefrigerationCLI demo-report <out_dir>")
            exit(1)
        }
        code = try runDemoReport(dataDir: dataDir, outDirPath: args[1])
    default:
        stderr("Unknown subcommand: \(cmd)")
        printUsage()
        code = 1
    }
    exit(code)
} catch {
    stderr("ERROR: \(error.localizedDescription)")
    exit(1)
}
