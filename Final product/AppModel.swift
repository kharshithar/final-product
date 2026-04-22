//
//  AppModel.swift
//  Final product
//
//  Created by K.Harshitha Reddy on 22/4/2026.
//

import SwiftUI
import Combine

// ── ENUMS ─────────────────────────────────────────────────────
enum StructureType { case beam, column }

enum SupportType: Equatable { case pin, roller, fixed }

enum LoadType: Equatable { case pointLoad, udl }

enum AppStep { case resize, supports, loads, results }

enum MaterialType: String, CaseIterable {
    case steel     = "Steel"
    case concrete  = "Concrete"
    case wood      = "Wood"
    case aluminium = "Aluminium"

    var E: Float {
        switch self {
        case .steel:     return 200e9
        case .concrete:  return 30e9
        case .wood:      return 12e9
        case .aluminium: return 70e9
        }
    }

    var elasticityLabel: String {
        switch self {
        case .steel:     return "200 GPa"
        case .concrete:  return "30 GPa"
        case .wood:      return "12 GPa"
        case .aluminium: return "70 GPa"
        }
    }
}

enum SectionShape: String, CaseIterable {
    case rectangular = "Rectangular"
    case circular    = "Circular"
    case iSection    = "I-Section"
}

// ── DATA MODELS ───────────────────────────────────────────────
struct SupportItem: Identifiable, Equatable {
    let id = UUID()
    var position: Float
    var type: SupportType
}

struct LoadItem: Identifiable, Equatable {
    let id = UUID()
    var position: Float
    var magnitude: Float
    var type: LoadType
}

// ── APP MODEL ─────────────────────────────────────────────────
class AppModel: ObservableObject {

    // Step
    @Published var currentStep: AppStep = .resize

    // Structure
    @Published var structureType: StructureType = .beam
    @Published var beamLength: Float = 0.6

    // Beam position in 3D
    @Published var beamX: Float = 0.0
    @Published var beamY: Float = 1.2
    @Published var beamZ: Float = -1.5

    // Material
    @Published var material: MaterialType = .steel

    // Section shape
    @Published var sectionShape: SectionShape = .rectangular

    // Rectangular section
    @Published var sectionWidth: Float  = 0.10
    @Published var sectionHeight: Float = 0.10

    // Circular section
    @Published var sectionDiameter: Float = 0.10

    // I-Section
    @Published var flangeWidth: Float = 0.10
    @Published var flangeThick: Float = 0.01
    @Published var webHeight:   Float = 0.08
    @Published var webThick:    Float = 0.006

    // Supports
    @Published var supports: [SupportItem] = []
    @Published var selectedSupportType: SupportType = .pin

    // Loads
    @Published var loads: [LoadItem] = []
    @Published var selectedLoadType: LoadType = .pointLoad
    @Published var loadMagnitude: Float = 10.0

    // Results
    @Published var RA: Float = 0
    @Published var RB: Float = 0
    @Published var MA: Float = 0
    @Published var MB: Float = 0
    @Published var maxBM: Float = 0
    @Published var maxSF: Float = 0
    @Published var maxDeflection: Float = 0
    @Published var beamCase: String = ""

    // Diagram display
    @Published var showSFD: Bool = true
    @Published var showBMD: Bool = true
    @Published var showDeflection: Bool = true
    @Published var diagramStyle: String = "3D"

    let minLength: Float = 0.3
    let maxLength: Float = 2.0

    // ── SECOND MOMENT OF AREA ─────────────────────────────────
    var momentOfInertia: Float {
        switch sectionShape {
        case .rectangular:
            return (sectionWidth * pow(sectionHeight, 3)) / 12

        case .circular:
            return (.pi * pow(sectionDiameter, 4)) / 64

        case .iSection:
            let flangeI = (flangeWidth * pow(flangeThick, 3)) / 12
                        + flangeWidth * flangeThick
                        * pow((webHeight / 2 + flangeThick / 2), 2)
            let webI    = (webThick * pow(webHeight, 3)) / 12
            return 2 * flangeI + webI
        }
    }

    var crossSectionArea: Float {
        switch sectionShape {
        case .rectangular:
            return sectionWidth * sectionHeight
        case .circular:
            return .pi * pow(sectionDiameter / 2, 2)
        case .iSection:
            return 2 * flangeWidth * flangeThick + webThick * webHeight
        }
    }

    var sectionLabel: String {
        switch sectionShape {
        case .rectangular:
            return String(format: "%.0f×%.0f mm",
                          sectionWidth * 1000, sectionHeight * 1000)
        case .circular:
            return String(format: "⌀%.0f mm", sectionDiameter * 1000)
        case .iSection:
            return String(format: "I %.0f×%.0f mm",
                          flangeWidth * 1000, webHeight * 1000)
        }
    }

    // ── HELPERS ───────────────────────────────────────────────
    func clamp(_ value: Float) -> Float {
        min(max(value, minLength), maxLength)
    }

    func resizeBeam(delta: Float) {
        beamLength = clamp(beamLength + delta)
        supports = supports.map {
            var s = $0
            s.position = max(-beamLength/2, min(beamLength/2, s.position))
            return s
        }
    }

    func addSupport(at x: Float) {
        guard supports.count < 2 else { return }
        let snapped = max(-beamLength/2, min(beamLength/2, x))
        supports.append(SupportItem(position: snapped,
                                    type: selectedSupportType))
    }

    func addLoad(at x: Float) {
        let snapped = max(-beamLength/2, min(beamLength/2, x))
        loads.append(LoadItem(position: snapped,
                              magnitude: loadMagnitude,
                              type: selectedLoadType))
    }

    func clearAll() {
        supports.removeAll()
        loads.removeAll()
        RA = 0; RB = 0; MA = 0; MB = 0
        maxBM = 0; maxSF = 0; maxDeflection = 0
        beamX = 0.0; beamY = 1.2; beamZ = -1.5
        beamCase = ""
        showSFD = true; showBMD = true; showDeflection = true
        diagramStyle = "3D"
        material = .steel
        sectionShape = .rectangular
        sectionWidth = 0.10; sectionHeight = 0.10
        sectionDiameter = 0.10
        flangeWidth = 0.10; flangeThick = 0.01
        webHeight = 0.08;   webThick = 0.006
        currentStep = .resize
    }

    // ── DETECT CASE ───────────────────────────────────────────
    func detectCase() -> String {
        let types       = supports.map { $0.type }
        let fixedCount  = types.filter { $0 == .fixed }.count
        let hasPin      = types.contains(.pin)
        let hasRoller   = types.contains(.roller)

        if fixedCount == 2                  { return "fixed-fixed" }
        if fixedCount == 1 && hasPin        { return "fixed-pin" }
        if fixedCount == 1 && hasRoller     { return "fixed-roller" }
        if hasPin && hasRoller              { return "simply-supported" }
        return "simply-supported"
    }

    // ── MAIN CALCULATE ────────────────────────────────────────
    func calculate() {
        guard supports.count == 2, !loads.isEmpty else { return }

        let sorted = supports.sorted { $0.position < $1.position }
        let posA   = sorted[0].position
        let posB   = sorted[1].position
        let L      = posB - posA
        guard L > 0.001 else { return }

        beamCase = detectCase()
        MA = 0; MB = 0

        switch beamCase {
        case "fixed-fixed":
            calculateFixedFixed(posA: posA, L: L)
        case "fixed-pin", "fixed-roller":
            calculateFixedPin(posA: posA, L: L)
        default:
            calculateSimplySupported(posA: posA, L: L)
        }

        // Max BM scan
        maxBM = 0
        for i in 0...200 {
            let xp = Float(i) * L / Float(200)
            let M  = bendingMoment(at: xp, posA: posA, L: L)
            if abs(M) > abs(maxBM) { maxBM = M }
        }

        // Max SF
        maxSF = max(abs(RA), abs(RB))

        // Deflection
        calculateDeflection(posA: posA, L: L)

        currentStep = .results
    }

    // ── CASE 1: SIMPLY SUPPORTED ──────────────────────────────
    func calculateSimplySupported(posA: Float, L: Float) {
        var momentAboutA: Float = 0
        var totalLoad: Float    = 0

        for load in loads {
            if load.type == .pointLoad {
                let d = load.position - posA
                momentAboutA += load.magnitude * d
                totalLoad    += load.magnitude
            } else {
                momentAboutA += load.magnitude * L * (L / 2)
                totalLoad    += load.magnitude * L
            }
        }
        RB = momentAboutA / L
        RA = totalLoad - RB
    }

    // ── CASE 2: FIXED-FIXED ───────────────────────────────────
    func calculateFixedFixed(posA: Float, L: Float) {
        var tRA: Float = 0
        var tRB: Float = 0
        var tMA: Float = 0
        var tMB: Float = 0

        for load in loads {
            if load.type == .pointLoad {
                let a = load.position - posA
                let b = L - a
                let P = load.magnitude
                tRA += P * b * b * (3*a + b) / pow(L, 3)
                tRB += P * a * a * (a + 3*b) / pow(L, 3)
                tMA += P * a * b * b          / pow(L, 2)
                tMB += P * a * a * b          / pow(L, 2)
            } else {
                let w = load.magnitude
                tRA += w * L / 2
                tRB += w * L / 2
                tMA += w * L * L / 12
                tMB += w * L * L / 12
            }
        }
        RA = tRA; RB = tRB; MA = tMA; MB = tMB
    }

    // ── CASE 3: FIXED-PIN / FIXED-ROLLER ─────────────────────
    func calculateFixedPin(posA: Float, L: Float) {
        let sorted     = supports.sorted { $0.position < $1.position }
        let isFixedAtA = sorted[0].type == .fixed

        var tRA: Float = 0
        var tRB: Float = 0
        var tMA: Float = 0

        for load in loads {
            if load.type == .pointLoad {
                let a = isFixedAtA
                    ? load.position - posA
                    : L - (load.position - posA)
                let b = L - a
                let P = load.magnitude
                let rb = P * b * (3*L*L - b*b) / (2 * pow(L, 3))
                let ra = P - rb
                let ma = P * a * b * b / pow(L, 2)
                tRA += isFixedAtA ? ra : rb
                tRB += isFixedAtA ? rb : ra
                tMA += ma
            } else {
                let w = load.magnitude
                let rb = 3 * w * L / 8
                let ra = 5 * w * L / 8
                let ma = w * L * L / 8
                tRA += isFixedAtA ? ra : rb
                tRB += isFixedAtA ? rb : ra
                tMA += ma
            }
        }
        RA = tRA; RB = tRB; MA = tMA
    }

    // ── BENDING MOMENT ────────────────────────────────────────
    func bendingMoment(at xp: Float, posA: Float, L: Float) -> Float {
        var M: Float = -MA + RA * xp
        for load in loads {
            if load.type == .pointLoad {
                let a = load.position - posA
                if xp > a { M -= load.magnitude * (xp - a) }
            } else {
                let w = load.magnitude
                M -= w * xp * xp / 2
            }
        }
        return M
    }

    // ── SHEAR FORCE ───────────────────────────────────────────
    func shearForce(at xp: Float, posA: Float, L: Float) -> Float {
        var sf = RA
        for load in loads {
            if load.type == .pointLoad {
                let a = load.position - posA
                if xp > a { sf -= load.magnitude }
            } else {
                sf -= load.magnitude * xp
            }
        }
        return sf
    }

    // ── DEFLECTION ────────────────────────────────────────────
    func calculateDeflection(posA: Float, L: Float) {
        let E = material.E
        let I = momentOfInertia
        maxDeflection = 0

        for load in loads {
            let P = load.magnitude * 1000   // kN → N
            let w = load.magnitude * 1000   // kN/m → N/m

            switch beamCase {
            case "simply-supported":
                if load.type == .pointLoad {
                    let a = load.position - posA
                    let b = L - a
                    maxDeflection += (P * a * a * b * b)
                                   / (3 * E * I * L) * 1000
                } else {
                    maxDeflection += (5 * w * pow(L, 4))
                                   / (384 * E * I) * 1000
                }

            case "fixed-fixed":
                if load.type == .pointLoad {
                    let a = load.position - posA
                    let b = L - a
                    maxDeflection += (P * pow(a, 3) * pow(b, 3))
                                   / (3 * E * I * pow(L, 3)) * 1000
                } else {
                    maxDeflection += (w * pow(L, 4))
                                   / (384 * E * I) * 1000
                }

            case "fixed-pin", "fixed-roller":
                if load.type == .pointLoad {
                    maxDeflection += (0.00932 * P * pow(L, 3))
                                   / (E * I) * 1000
                } else {
                    maxDeflection += (w * pow(L, 4))
                                   / (185 * E * I) * 1000
                }

            default:
                break
            }
        }
    }
}
