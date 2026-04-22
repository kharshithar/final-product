//
//  ContentView.swift
//  Final product
//
//  Created by K.Harshitha Reddy on 22/4/2026.
//
import SwiftUI

struct ContentView: View {

    @EnvironmentObject var appModel: AppModel
    @Environment(\.openImmersiveSpace) var openImmersiveSpace
    @Environment(\.dismissImmersiveSpace) var dismissImmersiveSpace
    @State private var isImmersive = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {

                // ── TITLE ──
                Text("Beam Analysis")
                    .font(.title.bold())
                    .padding(.top, 4)

                // ── START / EXIT ──
                Button(isImmersive ? "Exit Simulation" : "Start Simulation") {
                    Task {
                        if isImmersive {
                            await dismissImmersiveSpace()
                        } else {
                            await openImmersiveSpace(id: "ImmersiveSpace")
                        }
                        isImmersive.toggle()
                    }
                }
                .font(.headline.bold())
                .padding(.horizontal, 28)
                .padding(.vertical, 10)
                .background(isImmersive ? Color.red : Color.blue)
                .foregroundColor(.white)
                .cornerRadius(12)

                // ── STEP INDICATOR ──
                HStack(spacing: 5) {
                    ForEach([
                        (AppStep.resize,   "1.Size"),
                        (AppStep.supports, "2.Supports"),
                        (AppStep.loads,    "3.Loads"),
                        (AppStep.results,  "4.Results")
                    ], id: \.0.hashValue) { step, label in
                        Text(label)
                            .font(.caption.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(appModel.currentStep == step
                                        ? Color.blue : Color.gray.opacity(0.25))
                            .foregroundColor(appModel.currentStep == step
                                             ? .white : .primary)
                            .cornerRadius(8)
                    }
                }

                Divider()

                // ── STEP CONTENT ──
                switch appModel.currentStep {
                case .resize:   StepResizeView()
                case .supports: StepSupportsView()
                case .loads:    StepLoadsView()
                case .results:  StepResultsView()
                }

                // ── BEAM POSITION ──
                if isImmersive {
                    BeamPositionView()
                }

                // ── RESET ──
                Button("Reset Everything") { appModel.clearAll() }
                    .foregroundColor(.red)
                    .font(.callout)
                    .padding(.bottom, 16)
            }
            .padding(18)
        }
        .frame(minWidth: 420, maxWidth: 460)
    }
}


// ============================================================
// BEAM POSITION
// ============================================================

struct BeamPositionView: View {
    @EnvironmentObject var appModel: AppModel

    var body: some View {
        VStack(spacing: 8) {
            Text("Beam Position")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                posBtn("↑ Up")    { appModel.beamY += 0.1 }
                posBtn("↓ Down")  { appModel.beamY -= 0.1 }
                posBtn("← Left")  { appModel.beamX -= 0.1 }
                posBtn("Right →") { appModel.beamX += 0.1 }
            }
            HStack(spacing: 8) {
                posBtn("Closer")  { appModel.beamZ += 0.1 }
                posBtn("Further") { appModel.beamZ -= 0.1 }
                Button("Reset Position") {
                    appModel.beamX = 0
                    appModel.beamY = 1.2
                    appModel.beamZ = -1.5
                }
                .font(.caption.bold())
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.orange)
                .foregroundColor(.white)
                .cornerRadius(8)
            }
        }
        .padding(10)
        .background(Color.gray.opacity(0.15),
                    in: RoundedRectangle(cornerRadius: 10))
    }

    func posBtn(_ label: String,
                action: @escaping () -> Void) -> some View {
        Button(label, action: action)
            .font(.caption.bold())
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color.gray.opacity(0.3))
            .foregroundColor(.primary)
            .cornerRadius(8)
    }
}


// ============================================================
// STEP 1 — RESIZE + MATERIAL + SECTION
// ============================================================

struct StepResizeView: View {
    @EnvironmentObject var appModel: AppModel

    var body: some View {
        VStack(spacing: 12) {

            Text("Set Size, Material & Section")
                .font(.headline.bold())

            // ── BEAM / COLUMN ──
            HStack(spacing: 12) {
                typeBtn("🏗 Beam",
                        active: appModel.structureType == .beam) {
                    appModel.structureType = .beam
                }
                typeBtn("🏛 Column",
                        active: appModel.structureType == .column) {
                    appModel.structureType = .column
                }
            }

            // ── LENGTH ──
            VStack(spacing: 6) {
                HStack {
                    Text("Length:")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                    Spacer()
                    Text("\(String(format: "%.2f", appModel.beamLength)) m")
                        .font(.headline.bold())
                        .foregroundColor(.blue)
                }
                HStack(spacing: 8) {
                    sizeBtn("−−", color: .red)    { appModel.resizeBeam(delta: -0.2) }
                    sizeBtn("−",  color: .orange)  { appModel.resizeBeam(delta: -0.1) }
                    sizeBtn("+",  color: .green)   { appModel.resizeBeam(delta:  0.1) }
                    sizeBtn("++", color: .mint)    { appModel.resizeBeam(delta:  0.2) }
                }
            }
            .padding(8)
            .background(Color.blue.opacity(0.06),
                        in: RoundedRectangle(cornerRadius: 8))

            // ── MATERIAL ──
            VStack(spacing: 8) {
                Text("Material")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                // 2x2 grid to avoid cutoff
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        matBtn(.steel)
                        matBtn(.concrete)
                    }
                    HStack(spacing: 6) {
                        matBtn(.wood)
                        matBtn(.aluminium)
                    }
                }

                HStack {
                    Text("E = \(appModel.material.elasticityLabel)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("I = \(String(format: "%.3e", appModel.momentOfInertia)) m⁴")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(8)
            .background(Color.orange.opacity(0.06),
                        in: RoundedRectangle(cornerRadius: 8))

            // ── SECTION SHAPE ──
            VStack(spacing: 8) {
                Text("Cross Section")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 6) {
                    ForEach(SectionShape.allCases, id: \.self) { shape in
                        Button(shape.rawValue) {
                            appModel.sectionShape = shape
                        }
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(appModel.sectionShape == shape
                                    ? Color.purple
                                    : Color.gray.opacity(0.2))
                        .foregroundColor(appModel.sectionShape == shape
                                         ? .white : .primary)
                        .cornerRadius(8)
                    }
                }

                switch appModel.sectionShape {
                case .rectangular:
                    VStack(spacing: 6) {
                        dimRow("Width (b)",
                               value: $appModel.sectionWidth,
                               range: 0.05...1.0)
                        dimRow("Height (h)",
                               value: $appModel.sectionHeight,
                               range: 0.05...1.0)
                        Text("I = bh³/12 = \(String(format: "%.4e", appModel.momentOfInertia)) m⁴")
                            .font(.caption)
                            .foregroundColor(.purple)
                    }

                case .circular:
                    VStack(spacing: 6) {
                        dimRow("Diameter (d)",
                               value: $appModel.sectionDiameter,
                               range: 0.05...1.0)
                        Text("I = πd⁴/64 = \(String(format: "%.4e", appModel.momentOfInertia)) m⁴")
                            .font(.caption)
                            .foregroundColor(.purple)
                    }

                case .iSection:
                    VStack(spacing: 6) {
                        dimRow("Flange Width (bf)",
                               value: $appModel.flangeWidth,
                               range: 0.05...0.5)
                        dimRow("Flange Thick (tf)",
                               value: $appModel.flangeThick,
                               range: 0.005...0.05)
                        dimRow("Web Height (hw)",
                               value: $appModel.webHeight,
                               range: 0.05...0.5)
                        dimRow("Web Thick (tw)",
                               value: $appModel.webThick,
                               range: 0.003...0.03)
                        Text("I = \(String(format: "%.4e", appModel.momentOfInertia)) m⁴")
                            .font(.caption)
                            .foregroundColor(.purple)
                    }
                }

                HStack {
                    Text("Section: \(appModel.sectionLabel)")
                        .font(.caption)
                        .foregroundColor(.purple)
                    Spacer()
                    Text("A = \(String(format: "%.4e", appModel.crossSectionArea)) m²")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(8)
            .background(Color.purple.opacity(0.06),
                        in: RoundedRectangle(cornerRadius: 8))

            Button("Next: Add Supports →") {
                appModel.currentStep = .supports
            }
            .font(.subheadline.bold())
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(10)
        }
        .cardStyle()
    }

    func matBtn(_ mat: MaterialType) -> some View {
        Button(mat.rawValue) {
            appModel.material = mat
        }
        .font(.subheadline.bold())
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(appModel.material == mat
                    ? materialColor(mat)
                    : Color.gray.opacity(0.2))
        .foregroundColor(appModel.material == mat ? .white : .primary)
        .cornerRadius(8)
    }

    func typeBtn(_ label: String, active: Bool,
                 action: @escaping () -> Void) -> some View {
        Button(label, action: action)
            .font(.subheadline.bold())
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(active ? Color.blue : Color.gray.opacity(0.25))
            .foregroundColor(active ? .white : .primary)
            .cornerRadius(10)
    }

    func sizeBtn(_ label: String, color: Color,
                 action: @escaping () -> Void) -> some View {
        Button(label, action: action)
            .font(.headline.bold())
            .frame(width: 48, height: 36)
            .background(color.opacity(0.85))
            .foregroundColor(.white)
            .cornerRadius(8)
    }

    func dimRow(_ label: String,
                value: Binding<Float>,
                range: ClosedRange<Float>) -> some View {
        VStack(spacing: 3) {
            HStack {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(String(format: "%.0f", value.wrappedValue * 1000)) mm")
                    .font(.caption.bold())
                    .foregroundColor(.purple)
            }
            Slider(value: value, in: range, step: 0.005)
                .tint(.purple)
        }
    }

    func materialColor(_ mat: MaterialType) -> Color {
        switch mat {
        case .steel:     return .gray
        case .concrete:  return .brown
        case .wood:      return Color(red: 0.6, green: 0.4, blue: 0.2)
        case .aluminium: return .blue
        }
    }
}


// ============================================================
// STEP 2 — SUPPORTS
// ============================================================

struct StepSupportsView: View {
    @EnvironmentObject var appModel: AppModel

    var body: some View {
        VStack(spacing: 12) {

            Text("Add Supports")
                .font(.headline.bold())

            Text("Select type then tap beam or use quick buttons")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 8) {
                supportBtn("📌 Pin",    type: .pin)
                supportBtn("🔵 Roller", type: .roller)
                supportBtn("🔩 Fixed",  type: .fixed)
            }

            HStack(spacing: 8) {
                Button("← Left End") {
                    appModel.addSupport(at: -appModel.beamLength / 2)
                }
                .font(.caption.bold())
                .padding(8)
                .background(Color.green)
                .foregroundColor(.white)
                .cornerRadius(8)

                Button("Right End →") {
                    appModel.addSupport(at: appModel.beamLength / 2)
                }
                .font(.caption.bold())
                .padding(8)
                .background(Color.green)
                .foregroundColor(.white)
                .cornerRadius(8)
            }

            if !appModel.supports.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(appModel.supports.enumerated()),
                            id: \.1.id) { idx, s in
                        HStack {
                            Circle()
                                .fill(idx == 0 ? Color.green : Color.yellow)
                                .frame(width: 8, height: 8)
                            Text(supportLabel(s.type))
                            Spacer()
                            Text("x = \(String(format: "%.3f", s.position)) m")
                                .foregroundStyle(.secondary)
                        }
                        .font(.caption)
                    }
                }
                .padding(8)
                .background(Color.black.opacity(0.06),
                            in: RoundedRectangle(cornerRadius: 8))
            }

            HStack {
                Button("Clear") { appModel.supports.removeAll() }
                    .foregroundColor(.red)
                    .font(.caption)
                Spacer()
                Text("\(appModel.supports.count)/2 placed")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if appModel.supports.count == 2 {
                Button("Next: Add Loads →") {
                    appModel.currentStep = .loads
                }
                .font(.subheadline.bold())
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(Color.blue)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
        }
        .cardStyle()
    }

    func supportBtn(_ label: String, type: SupportType) -> some View {
        Button(label) { appModel.selectedSupportType = type }
            .font(.caption.bold())
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(appModel.selectedSupportType == type
                        ? Color.blue : Color.gray.opacity(0.25))
            .foregroundColor(appModel.selectedSupportType == type
                             ? .white : .primary)
            .cornerRadius(8)
    }

    func supportLabel(_ type: SupportType) -> String {
        switch type {
        case .pin:    return "📌 Pin"
        case .roller: return "🔵 Roller"
        case .fixed:  return "🔩 Fixed"
        }
    }
}


// ============================================================
// STEP 3 — LOADS
// ============================================================

struct StepLoadsView: View {
    @EnvironmentObject var appModel: AppModel
    @State private var customPosition: Float = 0.0

    var body: some View {
        VStack(spacing: 12) {

            Text("Add Loads")
                .font(.headline.bold())

            // Load type
            HStack(spacing: 10) {
                Button("⬇ Point Load") {
                    appModel.selectedLoadType = .pointLoad
                }
                .font(.subheadline.bold())
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(appModel.selectedLoadType == .pointLoad
                            ? Color.blue : Color.gray.opacity(0.25))
                .foregroundColor(appModel.selectedLoadType == .pointLoad
                                 ? .white : .primary)
                .cornerRadius(10)

                Button("▤ UDL") {
                    appModel.selectedLoadType = .udl
                }
                .font(.subheadline.bold())
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(appModel.selectedLoadType == .udl
                            ? Color.blue : Color.gray.opacity(0.25))
                .foregroundColor(appModel.selectedLoadType == .udl
                                 ? .white : .primary)
                .cornerRadius(10)
            }

            // ── MAGNITUDE with big live display ──
            VStack(spacing: 8) {
                // Big live readout
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Magnitude")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(appModel.selectedLoadType == .pointLoad
                             ? "\(String(format: "%.0f", appModel.loadMagnitude)) kN"
                             : "\(String(format: "%.0f", appModel.loadMagnitude)) kN/m")
                            .font(.system(size: 32, weight: .bold,
                                          design: .rounded))
                            .foregroundColor(.blue)
                    }
                    Spacer()
                    // Visual bar indicator
                    VStack(spacing: 2) {
                        Text("1")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        GeometryReader { geo in
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.gray.opacity(0.15))
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.blue.opacity(0.7))
                                    .frame(height: geo.size.height
                                           * CGFloat(appModel.loadMagnitude / 500))
                            }
                        }
                        .frame(width: 24, height: 60)
                        Text("500")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Slider(value: $appModel.loadMagnitude,
                       in: 1...500, step: 1)
                    .tint(.blue)

                // Fine tune buttons
                HStack(spacing: 5) {
                    magBtn("−50") { appModel.loadMagnitude = max(1, appModel.loadMagnitude - 50) }
                    magBtn("−10") { appModel.loadMagnitude = max(1, appModel.loadMagnitude - 10) }
                    magBtn("−1")  { appModel.loadMagnitude = max(1, appModel.loadMagnitude - 1) }
                    magBtn("+1")  { appModel.loadMagnitude = min(500, appModel.loadMagnitude + 1) }
                    magBtn("+10") { appModel.loadMagnitude = min(500, appModel.loadMagnitude + 10) }
                    magBtn("+50") { appModel.loadMagnitude = min(500, appModel.loadMagnitude + 50) }
                }
            }
            .padding(10)
            .background(Color.blue.opacity(0.06),
                        in: RoundedRectangle(cornerRadius: 10))

            // ── POSITION SLIDER (point load only) ──
            if appModel.selectedLoadType == .pointLoad {
                VStack(spacing: 6) {
                    HStack {
                        Text("Position from left end:")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(String(format: "%.2f", customPosition)) m")
                            .font(.headline.bold())
                            .foregroundColor(.orange)
                    }
                    Slider(value: $customPosition,
                           in: 0...appModel.beamLength,
                           step: 0.01)
                        .tint(.orange)

                    // Preset buttons
                    HStack(spacing: 5) {
                        ForEach([
                            ("L/4",  appModel.beamLength / 4),
                            ("L/3",  appModel.beamLength / 3),
                            ("L/2",  appModel.beamLength / 2),
                            ("2L/3", 2 * appModel.beamLength / 3),
                            ("3L/4", 3 * appModel.beamLength / 4)
                        ], id: \.0) { label, pos in
                            Button(label) { customPosition = pos }
                                .font(.caption.bold())
                                .padding(.horizontal, 7)
                                .padding(.vertical, 5)
                                .background(Color.orange.opacity(0.15))
                                .foregroundColor(.orange)
                                .cornerRadius(6)
                        }
                    }
                }
                .padding(10)
                .background(Color.orange.opacity(0.06),
                            in: RoundedRectangle(cornerRadius: 10))
            }

            // ── PLACE BUTTON ──
            Button(appModel.selectedLoadType == .pointLoad
                   ? "Place \(String(format: "%.0f", appModel.loadMagnitude))kN at \(String(format: "%.2f", customPosition))m"
                   : "Apply \(String(format: "%.0f", appModel.loadMagnitude))kN/m UDL") {
                if appModel.selectedLoadType == .pointLoad {
                    let x = customPosition - appModel.beamLength / 2
                    appModel.addLoad(at: x)
                } else {
                    appModel.addLoad(at: 0)
                }
            }
            .font(.subheadline.bold())
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(Color.purple)
            .foregroundColor(.white)
            .cornerRadius(10)

            // Placed loads
            if !appModel.loads.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Placed Loads:")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    ForEach(appModel.loads) { l in
                        HStack {
                            Text(l.type == .pointLoad ? "⬇" : "▤")
                            Text("\(String(format: "%.0f", l.magnitude)) \(l.type == .pointLoad ? "kN" : "kN/m")")
                                .bold()
                            Spacer()
                            if l.type == .pointLoad {
                                let fromLeft = l.position + appModel.beamLength / 2
                                Text("\(String(format: "%.2f", fromLeft))m from left")
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("Full span")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .font(.caption)
                    }
                }
                .padding(8)
                .background(Color.black.opacity(0.06),
                            in: RoundedRectangle(cornerRadius: 8))
            }

            HStack {
                Button("Clear Loads") { appModel.loads.removeAll() }
                    .foregroundColor(.red)
                    .font(.caption)
                Spacer()
                if !appModel.loads.isEmpty {
                    Button("Calculate →") { appModel.calculate() }
                        .font(.subheadline.bold())
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
            }
        }
        .cardStyle()
        .onAppear {
            customPosition = appModel.beamLength / 2
        }
    }

    func magBtn(_ label: String,
                action: @escaping () -> Void) -> some View {
        Button(label, action: action)
            .font(.caption.bold())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Color.gray.opacity(0.25))
            .foregroundColor(.primary)
            .cornerRadius(6)
    }
}


// ============================================================
// STEP 4 — RESULTS
// ============================================================

struct StepResultsView: View {
    @EnvironmentObject var appModel: AppModel

    var body: some View {
        VStack(spacing: 12) {

            Text("Results")
                .font(.headline.bold())

            // Badges
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    badge(appModel.beamCase.isEmpty
                          ? "—" : appModel.beamCase.capitalized,
                          color: .blue)
                    badge(appModel.material.rawValue, color: .orange)
                    badge(appModel.sectionLabel,      color: .purple)
                }
            }

            // Results grid
            VStack(spacing: 0) {
                resultRow("Reaction A (RA)",
                          val: appModel.RA,   unit: "kN",    color: .green)
                Divider()
                resultRow("Reaction B (RB)",
                          val: appModel.RB,   unit: "kN",    color: .yellow)
                if appModel.MA != 0 {
                    Divider()
                    resultRow("Fixed Moment A (MA)",
                              val: appModel.MA,  unit: "kN·m", color: .orange)
                }
                if appModel.MB != 0 {
                    Divider()
                    resultRow("Fixed Moment B (MB)",
                              val: appModel.MB,  unit: "kN·m", color: .orange)
                }
                Divider()
                resultRow("Max Bending Moment",
                          val: appModel.maxBM,  unit: "kN·m", color: .white)
                Divider()
                resultRow("Max Shear Force",
                          val: appModel.maxSF,  unit: "kN",   color: .orange)
                Divider()
                resultRow("Max Deflection",
                          val: appModel.maxDeflection,
                          unit: "mm", color: .cyan)
                Divider()
                resultRow("E (Youngs Modulus)",
                          val: appModel.material.E / 1e9,
                          unit: "GPa", color: .gray)
                Divider()
                resultRow("I (Moment of Inertia)",
                          val: appModel.momentOfInertia * 1e8,
                          unit: "×10⁻⁸ m⁴", color: .gray)
            }
            .padding(10)
            .background(Color.black.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 10))

            Divider()

            // Diagram controls
            VStack(spacing: 8) {
                Text("Diagram Style")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    diagStyleBtn("3D Blocks", style: "3D")
                    diagStyleBtn("Lines",     style: "Line")
                }

                Text("Show / Hide")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    toggleBtn("SFD",
                              active: appModel.showSFD,
                              color: .green) { appModel.showSFD.toggle() }
                    toggleBtn("BMD",
                              active: appModel.showBMD,
                              color: .blue)  { appModel.showBMD.toggle() }
                    toggleBtn("Deflection",
                              active: appModel.showDeflection,
                              color: .cyan)  { appModel.showDeflection.toggle() }
                }
            }
            .padding(10)
            .background(Color.black.opacity(0.06),
                        in: RoundedRectangle(cornerRadius: 10))

            Button("Start Over") { appModel.clearAll() }
                .font(.subheadline.bold())
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .background(Color.red)
                .foregroundColor(.white)
                .cornerRadius(10)
        }
        .cardStyle()
    }

    func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption.bold())
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.15))
            .foregroundColor(color)
            .cornerRadius(6)
    }

    func resultRow(_ label: String, val: Float,
                   unit: String, color: Color) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(String(format: "%.4f", val))
                .font(.caption.bold())
                .foregroundColor(color)
            Text(unit)
                .font(.caption2)
                .foregroundColor(color.opacity(0.7))
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 4)
    }

    func diagStyleBtn(_ label: String, style: String) -> some View {
        Button(label) { appModel.diagramStyle = style }
            .font(.caption.bold())
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(appModel.diagramStyle == style
                        ? Color.blue : Color.gray.opacity(0.25))
            .foregroundColor(appModel.diagramStyle == style
                             ? .white : .primary)
            .cornerRadius(8)
    }

    func toggleBtn(_ label: String, active: Bool,
                   color: Color,
                   action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: active
                      ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(active ? color : .gray)
                Text(label)
                    .font(.caption.bold())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(active ? color.opacity(0.15) : Color.gray.opacity(0.1))
        .foregroundColor(active ? color : .gray)
        .cornerRadius(8)
    }
}


// ============================================================
// VIEW MODIFIERS
// ============================================================

extension View {
    func cardStyle() -> some View {
        self.padding(14)
            .background(
                Color(uiColor: .systemBackground).opacity(0.88),
                in: RoundedRectangle(cornerRadius: 14))
            .shadow(color: .black.opacity(0.10),
                    radius: 6, x: 0, y: 2)
    }
}
