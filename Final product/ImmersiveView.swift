//
//  ImmersiveView.swift
//  Final product
//
//  Created by K.Harshitha Reddy on 22/4/2026.
//

import SwiftUI
import RealityKit

// ============================================================
// MARK: - REDRAW MODIFIER
// ============================================================

// ============================================================
// MARK: - REDRAW MODIFIERS (split to help Swift type checker)
// ============================================================

struct RedrawModifier1: ViewModifier {
    let vm: AppModel
    let redraw: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: vm.beamLength)      { _, _ in redraw() }
            .onChange(of: vm.supports.count)  { _, _ in redraw() }
            .onChange(of: vm.loads.count)     { _, _ in redraw() }
            .onChange(of: vm.currentStep)     { _, _ in redraw() }
            .onChange(of: vm.structureType)   { _, _ in redraw() }
            .onChange(of: vm.diagramStyle)    { _, _ in redraw() }
            .onChange(of: vm.showSFD)         { _, _ in redraw() }
            .onChange(of: vm.showBMD)         { _, _ in redraw() }
    }
}

struct RedrawModifier2: ViewModifier {
    let vm: AppModel
    let redraw: () -> Void
    let updateAnchor: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: vm.showDeflection)  { _, _ in redraw() }
            .onChange(of: vm.material)        { _, _ in redraw() }
            .onChange(of: vm.sectionShape)    { _, _ in redraw() }
            .onChange(of: vm.sectionWidth)    { _, _ in redraw() }
            .onChange(of: vm.sectionHeight)   { _, _ in redraw() }
            .onChange(of: vm.sectionDiameter) { _, _ in redraw() }
            .onChange(of: vm.beamX)           { _, _ in updateAnchor() }
            .onChange(of: vm.beamY)           { _, _ in updateAnchor() }
            .onChange(of: vm.beamZ)           { _, _ in updateAnchor() }
    }
}

// ============================================================
// MARK: - IMMERSIVE VIEW
// ============================================================

struct ImmersiveView: View {

    @EnvironmentObject var vm: AppModel
    @StateObject private var voice = VoiceManager()
    @State private var rootAnchor: AnchorEntity?
    @State private var beamEntity: ModelEntity?

    var body: some View {
        RealityView { content in
            let anchor = AnchorEntity(world: [vm.beamX, vm.beamY, vm.beamZ])
            rootAnchor = anchor
            content.add(anchor)
            fullRedraw()
        }

        // ── TAP ───────────────────────────────────────────────
        .gesture(
            SpatialTapGesture()
                .targetedToAnyEntity()
                .onEnded { value in
                    guard let beam = beamEntity,
                          value.entity.name == "beam" else { return }
                    let local = value.convert(
                        value.location3D, from: .global, to: beam)
                    let x = max(-vm.beamLength / 2,
                                min(vm.beamLength / 2, local.x))
                    switch vm.currentStep {
                    case .supports: vm.addSupport(at: x)
                    case .loads:    vm.addLoad(at: x)
                    default: break
                    }
                    fullRedraw()
                }
        )

        // ── DRAG ──────────────────────────────────────────────
        .gesture(
            DragGesture()
                .targetedToAnyEntity()
                .onChanged { value in
                    guard let anchor = rootAnchor else { return }
                    let dx = Float(value.translation.width)  * 0.0003
                    let dy = Float(value.translation.height) * 0.0003
                    anchor.position.x = vm.beamX + dx
                    anchor.position.y = vm.beamY - dy
                }
                .onEnded { value in
                    guard let anchor = rootAnchor else { return }
                    vm.beamX = anchor.position.x
                    vm.beamY = anchor.position.y
                }
        )

        // ── VOICE ─────────────────────────────────────────────
        .onAppear  { voice.startListening() }
        .onDisappear { voice.stopListening() }
        .onChange(of: voice.command) { _, cmd in handleVoice(cmd) }

        // ── ALL OTHER CHANGES ─────────────────────────────────
        .modifier(RedrawModifier1(vm: vm, redraw: fullRedraw))
        .modifier(RedrawModifier2(vm: vm, redraw: fullRedraw,
                                  updateAnchor: updateAnchor))
    }

    // ── ANCHOR UPDATE ─────────────────────────────────────────
    func updateAnchor() {
        guard let anchor = rootAnchor else { return }
        anchor.position = SIMD3<Float>(vm.beamX, vm.beamY, vm.beamZ)
        fullRedraw()
    }

    // ── VOICE HANDLER ─────────────────────────────────────────
    func handleVoice(_ cmd: String) {
        if cmd.contains("longer")  { vm.resizeBeam(delta:  0.1); fullRedraw() }
        if cmd.contains("shorter") { vm.resizeBeam(delta: -0.1); fullRedraw() }
        if cmd.contains("reset")   { vm.clearAll() }
    }

    // ── FULL REDRAW ───────────────────────────────────────────
    func fullRedraw() {
        guard let anchor = rootAnchor else { return }
        anchor.children.removeAll()

        let beam = makeStructure()
        anchor.addChild(beam)
        beamEntity = beam

        drawDimensionLine(on: beam)
        drawSupports(on: beam)
        drawLoads(on: beam)
        drawStepHint(on: beam)

        if vm.currentStep == .results {
            drawResultsPanel(on: anchor)
            if vm.showSFD        { anchor.addChild(makeSFDPanel()) }
            if vm.showBMD        { anchor.addChild(makeBMDPanel()) }
            if vm.showDeflection { anchor.addChild(makeDeflectionPanel()) }
        }
    }

    // ── STRUCTURE ─────────────────────────────────────────────
    func makeStructure() -> ModelEntity {
        let matColor: UIColor
        let isMetallic: Bool

        switch vm.material {
        case .steel:
            matColor = UIColor(red: 0.4, green: 0.45, blue: 0.5, alpha: 1.0)
            isMetallic = true
        case .concrete:
            matColor = UIColor(red: 0.7, green: 0.7, blue: 0.65, alpha: 1.0)
            isMetallic = false
        case .wood:
            matColor = UIColor(red: 0.6, green: 0.4, blue: 0.2, alpha: 1.0)
            isMetallic = false
        case .aluminium:
            matColor = UIColor(red: 0.75, green: 0.8, blue: 0.85, alpha: 1.0)
            isMetallic = true
        }

        let mat = [SimpleMaterial(color: matColor, isMetallic: isMetallic)]
        let group = ModelEntity()

        switch vm.sectionShape {

        case .rectangular:
            let beam = ModelEntity(
                mesh: .generateBox(
                    size: vm.structureType == .beam
                        ? [vm.beamLength, vm.sectionHeight, vm.sectionWidth]
                        : [vm.sectionWidth, vm.beamLength, vm.sectionHeight],
                    cornerRadius: 0.003),
                materials: mat)
            beam.name = "beam"
            beam.generateCollisionShapes(recursive: true)
            beam.components.set(InputTargetComponent())
            return beam

        case .circular:
            let beam = ModelEntity(
                mesh: .generateCylinder(
                    height: vm.beamLength,
                    radius: vm.sectionDiameter / 2),
                materials: mat)

            if vm.structureType == .beam {
                beam.orientation = simd_quatf(angle: .pi/2, axis: [0, 0, 1])
            }
            beam.name = "beam"
            beam.generateCollisionShapes(recursive: true)
            beam.components.set(InputTargetComponent())
            return beam

        case .iSection:
            // Build I-section from 3 boxes:
            // Top flange + Web + Bottom flange
            let bf = vm.flangeWidth
            let tf = vm.flangeThick
            let hw = vm.webHeight
            let tw = vm.webThick
            let L  = vm.beamLength

            // Top flange
            let topFlange = ModelEntity(
                mesh: .generateBox(size: [L, tf, bf], cornerRadius: 0.001),
                materials: mat)
            topFlange.position = [0, (hw/2 + tf/2), 0]

            // Bottom flange
            let botFlange = ModelEntity(
                mesh: .generateBox(size: [L, tf, bf], cornerRadius: 0.001),
                materials: mat)
            botFlange.position = [0, -(hw/2 + tf/2), 0]

            // Web
            let web = ModelEntity(
                mesh: .generateBox(size: [L, hw, tw], cornerRadius: 0.001),
                materials: mat)
            web.position = [0, 0, 0]

            // Invisible collision box covering full I shape
            let totalH = hw + 2 * tf
            let collisionBox = ModelEntity(
                mesh: .generateBox(size: [L, totalH, bf]),
                materials: [SimpleMaterial(
                    color: .clear, isMetallic: false)])
            collisionBox.name = "beam"
            collisionBox.generateCollisionShapes(recursive: true)
            collisionBox.components.set(InputTargetComponent())

            group.addChild(topFlange)
            group.addChild(botFlange)
            group.addChild(web)
            group.addChild(collisionBox)

            // Column orientation
            if vm.structureType == .column {
                group.orientation = simd_quatf(angle: .pi/2, axis: [0, 0, 1])
            }

            group.name = "beam"
            return group
        }
    }

    // ── DIMENSION LINE ────────────────────────────────────────
    func drawDimensionLine(on beam: ModelEntity) {
        let L = vm.beamLength

        let line = ModelEntity(
            mesh: .generateBox(size: [L, 0.003, 0.003]),
            materials: [SimpleMaterial(color: .lightGray,
                                       isMetallic: false)]
        )
        line.position = [0, -0.22, 0]
        beam.addChild(line)

        for x in [-L/2, L/2] {
            let tick = ModelEntity(
                mesh: .generateBox(size: [0.003, 0.02, 0.003]),
                materials: [SimpleMaterial(color: .lightGray,
                                           isMetallic: false)]
            )
            tick.position = [x, -0.22, 0]
            beam.addChild(tick)
        }

        let lbl = makeLabel(
            "L = \(String(format: "%.2f", L)) m  |  " +
            "\(vm.material.rawValue)  |  " +
            "\(vm.sectionLabel)",
            color: .lightGray, size: 0.020)
        lbl.position = [-L/2, -0.265, 0]
        beam.addChild(lbl)
    }

    // ── SUPPORTS ──────────────────────────────────────────────
    func drawSupports(on beam: ModelEntity) {
        for support in vm.supports {
            switch support.type {

            case .pin:
                let g = ModelEntity()

                let tri = ModelEntity(
                    mesh: .generateCone(height: 0.10, radius: 0.06),
                    materials: [SimpleMaterial(color: .systemGreen,
                                              isMetallic: true)]
                )
                tri.orientation = simd_quatf(angle: .pi, axis: [1,0,0])
                tri.position    = [0, -0.08, 0]

                let base = ModelEntity(
                    mesh: .generateBox(size: [0.14, 0.012, 0.06]),
                    materials: [SimpleMaterial(color: .systemGreen,
                                              isMetallic: true)]
                )
                base.position = [0, -0.135, 0]

                let ground = ModelEntity(
                    mesh: .generateBox(size: [0.18, 0.006, 0.07]),
                    materials: [SimpleMaterial(color: .gray,
                                              isMetallic: false)]
                )
                ground.position = [0, -0.144, 0]

                let lbl = makeLabel("PIN", color: .systemGreen, size: 0.018)
                lbl.position = [-0.018, -0.175, 0]

                g.addChild(tri); g.addChild(base)
                g.addChild(ground); g.addChild(lbl)
                g.position = [support.position, -0.03, 0]
                beam.addChild(g)

            case .roller:
                let g = ModelEntity()

                let tri = ModelEntity(
                    mesh: .generateCone(height: 0.10, radius: 0.06),
                    materials: [SimpleMaterial(color: .systemYellow,
                                              isMetallic: true)]
                )
                tri.orientation = simd_quatf(angle: .pi, axis: [1,0,0])
                tri.position    = [0, -0.08, 0]

                let roller = ModelEntity(
                    mesh: .generateCylinder(height: 0.06, radius: 0.025),
                    materials: [SimpleMaterial(color: .systemYellow,
                                              isMetallic: true)]
                )
                roller.orientation = simd_quatf(angle: .pi/2, axis: [1,0,0])
                roller.position    = [0, -0.155, 0]

                let ground = ModelEntity(
                    mesh: .generateBox(size: [0.18, 0.006, 0.07]),
                    materials: [SimpleMaterial(color: .gray,
                                              isMetallic: false)]
                )
                ground.position = [0, -0.182, 0]

                let lbl = makeLabel("ROLLER", color: .systemYellow,
                                    size: 0.018)
                lbl.position = [-0.03, -0.205, 0]

                g.addChild(tri); g.addChild(roller)
                g.addChild(ground); g.addChild(lbl)
                g.position = [support.position, -0.03, 0]
                beam.addChild(g)

            case .fixed:
                let g = ModelEntity()
                let side: Float = support.position < 0 ? -1 : 1

                let wall = ModelEntity(
                    mesh: .generateBox(size: [0.04, 0.20, 0.08]),
                    materials: [SimpleMaterial(color: .brown,
                                              isMetallic: true)]
                )
                wall.position = [side * 0.032, -0.07, 0]

                for i in 0..<6 {
                    let dy = -0.085 + Float(i) * 0.034
                    let hatch = ModelEntity(
                        mesh: .generateBox(size: [0.032, 0.005, 0.005]),
                        materials: [SimpleMaterial(color: .black,
                                                  isMetallic: false)]
                    )
                    hatch.position = [side * 0.058, dy, 0]
                    g.addChild(hatch)
                }

                let lbl = makeLabel("FIXED", color: .brown, size: 0.018)
                lbl.position = [side * 0.02 - 0.02, -0.185, 0]

                g.addChild(wall); g.addChild(lbl)
                g.position = [support.position, -0.03, 0]
                beam.addChild(g)
            }
        }
    }

    // ── LOADS ─────────────────────────────────────────────────
    func drawLoads(on beam: ModelEntity) {
        for load in vm.loads {
            if load.type == .pointLoad {
                let arrow = makeArrow(color: .systemBlue, height: 0.22)
                arrow.position = [load.position, 0.03, 0]
                beam.addChild(arrow)

                let lbl = makeLabel(
                    "\(String(format: "%.0f", load.magnitude)) kN",
                    color: .systemBlue, size: 0.026)
                lbl.position = [load.position + 0.02, 0.27, 0]
                beam.addChild(lbl)

                let fromLeft = load.position + vm.beamLength / 2
                let posLbl = makeLabel(
                    "\(String(format: "%.2f", fromLeft)) m",
                    color: UIColor.systemBlue.withAlphaComponent(0.7),
                    size: 0.018)
                posLbl.position = [load.position + 0.02, 0.24, 0]
                beam.addChild(posLbl)

            } else {
                let count = 10
                for i in 0...count {
                    let x = -vm.beamLength/2
                              + Float(i) * vm.beamLength / Float(count)
                    let arrow = makeArrow(color: .systemPurple,
                                         height: 0.12, small: true)
                    arrow.position = [x, 0.03, 0]
                    beam.addChild(arrow)
                }

                let bar = ModelEntity(
                    mesh: .generateBox(
                        size: [vm.beamLength, 0.008, 0.014]),
                    materials: [SimpleMaterial(color: .systemPurple,
                                              isMetallic: false)]
                )
                bar.position = [0, 0.155, 0]
                beam.addChild(bar)

                let lbl = makeLabel(
                    "\(String(format: "%.0f", load.magnitude)) kN/m",
                    color: .systemPurple, size: 0.026)
                lbl.position = [-0.05, 0.185, 0]
                beam.addChild(lbl)
            }
        }
    }

    // ── ARROW HELPER ──────────────────────────────────────────
    func makeArrow(color: UIColor, height: Float = 0.22,
                   small: Bool = false) -> ModelEntity {
        let r: Float = small ? 0.005 : 0.008
        let arrow = ModelEntity()

        let shaft = ModelEntity(
            mesh: .generateCylinder(height: height, radius: r),
            materials: [SimpleMaterial(color: color, isMetallic: false)]
        )
        let head = ModelEntity(
            mesh: .generateCone(height: 0.05, radius: 0.018),
            materials: [SimpleMaterial(color: color, isMetallic: false)]
        )
        shaft.position = [0, height/2 + 0.025, 0]
        head.position  = [0, 0.025, 0]
        head.orientation = simd_quatf(angle: .pi, axis: [1, 0, 0])

        arrow.addChild(shaft)
        arrow.addChild(head)
        arrow.generateCollisionShapes(recursive: true)
        arrow.components.set(InputTargetComponent())
        return arrow
    }

    // ── STEP HINT ─────────────────────────────────────────────
    func drawStepHint(on beam: ModelEntity) {
        guard vm.currentStep != .results else { return }
        let hint: String
        switch vm.currentStep {
        case .resize:   hint = "Use panel to resize & set material"
        case .supports: hint = "Tap beam to place support"
        case .loads:    hint = "Use panel to place load"
        default:        hint = ""
        }
        guard !hint.isEmpty else { return }
        let lbl = makeLabel(hint, color: .white, size: 0.026)
        lbl.position = [-0.18, 0.25, 0]
        beam.addChild(lbl)
    }

    // ============================================================
    // MARK: - RESULTS PANEL
    // ============================================================
    func drawResultsPanel(on anchor: AnchorEntity) {
        let panel = ModelEntity()
        let pw: Float = 0.40
        let ph: Float = 0.36

        let bg = ModelEntity(
            mesh: .generateBox(size: [pw, ph, 0.008],
                               cornerRadius: 0.01),
            materials: [SimpleMaterial(
                color: UIColor(red: 0.04, green: 0.04,
                               blue: 0.10, alpha: 0.95),
                isMetallic: false)]
        )
        panel.addChild(bg)

        let title = makeLabel("RESULTS", color: .white, size: 0.024)
        title.position = [-pw/2 + 0.015, ph/2 - 0.030, 0.009]
        panel.addChild(title)

        let caseLbl = makeLabel(
            vm.beamCase.uppercased() + "  |  " +
            vm.material.rawValue.uppercased() + "  |  " +
            vm.sectionLabel,
            color: .systemBlue, size: 0.016)
        caseLbl.position = [-pw/2 + 0.015, ph/2 - 0.056, 0.009]
        panel.addChild(caseLbl)

        let div = ModelEntity(
            mesh: .generateBox(size: [pw - 0.02, 0.002, 0.002]),
            materials: [SimpleMaterial(color: .gray, isMetallic: false)]
        )
        div.position = [0, ph/2 - 0.072, 0.009]
        panel.addChild(div)

        var rows: [(String, String, UIColor)] = [
            ("RA",
             String(format: "%.4f kN",   vm.RA),   .systemGreen),
            ("RB",
             String(format: "%.4f kN",   vm.RB),   .systemYellow),
            ("Max BM",
             String(format: "%.4f kN·m", vm.maxBM), .white),
            ("Max SF",
             String(format: "%.4f kN",   vm.maxSF), .systemOrange),
            ("Max δ",
             String(format: "%.5f mm", vm.maxDeflection), .cyan),
            ("E",
             vm.material.elasticityLabel,            .lightGray),
            ("I",
             String(format: "%.3e m⁴", vm.momentOfInertia), .lightGray)
        ]

        if vm.MA != 0 {
            rows.insert(("MA",
                          String(format: "%.4f kN·m", vm.MA),
                          .systemOrange), at: 2)
        }
        if vm.MB != 0 {
            rows.insert(("MB",
                          String(format: "%.4f kN·m", vm.MB),
                          .systemOrange), at: 3)
        }

        for (i, (key, val, col)) in rows.enumerated() {
            let y = ph/2 - 0.095 - Float(i) * 0.036

            let keyLbl = makeLabel(key, color: .lightGray, size: 0.018)
            keyLbl.position = [-pw/2 + 0.015, y, 0.009]
            panel.addChild(keyLbl)

            let valLbl = makeLabel(val, color: col, size: 0.020)
            valLbl.position = [-pw/2 + 0.10, y, 0.009]
            panel.addChild(valLbl)
        }

        panel.position = [vm.beamLength/2 + 0.28, 0.05, 0]
        anchor.addChild(panel)
    }

    // ============================================================
    // MARK: - SFD PANEL
    // ============================================================
    func makeSFDPanel() -> ModelEntity {
        let panel = ModelEntity()
        guard vm.supports.count == 2 else { return panel }

        let sorted   = vm.supports.sorted { $0.position < $1.position }
        let posA     = sorted[0].position
        let posB     = sorted[1].position
        let L        = posB - posA
        let segments = 100
        let pw: Float = max(vm.beamLength + 0.15, 0.4)
        let ph: Float = 0.28

        let bg = ModelEntity(
            mesh: .generateBox(size: [pw, ph, 0.008],
                               cornerRadius: 0.01),
            materials: [SimpleMaterial(
                color: UIColor(red: 0.0, green: 0.08,
                               blue: 0.02, alpha: 0.92),
                isMetallic: false)]
        )
        panel.addChild(bg)

        let title = makeLabel("SHEAR FORCE DIAGRAM (SFD)",
                              color: .systemGreen, size: 0.020)
        title.position = [-pw/2 + 0.015, ph/2 - 0.028, 0.009]
        panel.addChild(title)

        let sfLbl = makeLabel(
            "Max SF = \(String(format: "%.3f", vm.maxSF)) kN",
            color: .white, size: 0.017)
        sfLbl.position = [-pw/2 + 0.015, ph/2 - 0.052, 0.009]
        panel.addChild(sfLbl)

        var maxSF: Float = 0.001
        for i in 0...segments {
            let xp = Float(i) * L / Float(segments)
            let sf = abs(vm.shearForce(at: xp, posA: posA, L: L))
            if sf > maxSF { maxSF = sf }
        }

        let drawW   = pw - 0.06
        let drawH   = ph - 0.10
        let scaleX  = drawW / L
        let scaleY  = drawH / (2 * maxSF)
        let originX = -pw/2 + 0.03
        let originY: Float = 0.0

        let zero = ModelEntity(
            mesh: .generateBox(size: [drawW, 0.003, 0.006]),
            materials: [SimpleMaterial(
                color: .white.withAlphaComponent(0.3),
                isMetallic: false)]
        )
        zero.position = [originX + drawW/2, originY, 0.009]
        panel.addChild(zero)

        if vm.diagramStyle == "3D" {
            for i in 0..<segments {
                let t   = Float(i) / Float(segments - 1)
                let xp  = t * L
                let sf  = vm.shearForce(at: xp, posA: posA, L: L)
                let h   = max(abs(sf) * scaleY, 0.003)
                let col: UIColor = sf >= 0 ? .systemGreen : .systemOrange

                let seg = ModelEntity(
                    mesh: .generateBox(
                        size: [L/Float(segments)*scaleX*1.05, h, 0.01]),
                    materials: [SimpleMaterial(color: col,
                                              isMetallic: false)]
                )
                seg.position = [
                    originX + xp * scaleX,
                    originY + (sf >= 0 ? h/2 : -h/2),
                    0.009
                ]
                panel.addChild(seg)
            }
        } else {
            for i in 0..<segments {
                let t1  = Float(i)   / Float(segments)
                let t2  = Float(i+1) / Float(segments)
                let xp1 = t1 * L
                let xp2 = t2 * L
                let sf1 = vm.shearForce(at: xp1, posA: posA, L: L)
                let sf2 = vm.shearForce(at: xp2, posA: posA, L: L)
                let x1  = originX + xp1 * scaleX
                let x2  = originX + xp2 * scaleX
                let y1  = originY + sf1 * scaleY
                let y2  = originY + sf2 * scaleY
                drawLineSeg(on: panel, x1: x1, y1: y1,
                            x2: x2, y2: y2,
                            color: .systemGreen, z: 0.009)
            }
        }

        panel.position = [-(vm.beamLength/2 + pw/2 + 0.08), 0.05, 0]
        return panel
    }

    // ============================================================
    // MARK: - BMD PANEL
    // ============================================================
    func makeBMDPanel() -> ModelEntity {
        let panel = ModelEntity()
        guard vm.supports.count == 2 else { return panel }

        let sorted   = vm.supports.sorted { $0.position < $1.position }
        let posA     = sorted[0].position
        let posB     = sorted[1].position
        let L        = posB - posA
        let segments = 100
        let pw: Float = max(vm.beamLength + 0.15, 0.4)
        let ph: Float = 0.28

        let bg = ModelEntity(
            mesh: .generateBox(size: [pw, ph, 0.008],
                               cornerRadius: 0.01),
            materials: [SimpleMaterial(
                color: UIColor(red: 0.02, green: 0.02,
                               blue: 0.12, alpha: 0.92),
                isMetallic: false)]
        )
        panel.addChild(bg)

        let title = makeLabel("BENDING MOMENT DIAGRAM (BMD)",
                              color: .white, size: 0.020)
        title.position = [-pw/2 + 0.015, ph/2 - 0.028, 0.009]
        panel.addChild(title)

        let bmLbl = makeLabel(
            "Max BM = \(String(format: "%.3f", vm.maxBM)) kN·m",
            color: .white, size: 0.017)
        bmLbl.position = [-pw/2 + 0.015, ph/2 - 0.052, 0.009]
        panel.addChild(bmLbl)

        var maxM: Float = 0.001
        for i in 0...segments {
            let xp = Float(i) * L / Float(segments)
            let M  = abs(vm.bendingMoment(at: xp, posA: posA, L: L))
            if M > maxM { maxM = M }
        }

        let drawW    = pw - 0.06
        let drawH    = ph - 0.10
        let scaleX   = drawW / L
        let scaleY   = drawH / maxM
        let originX  = -pw/2 + 0.03
        let baseline: Float = ph/2 - 0.07

        let base = ModelEntity(
            mesh: .generateBox(size: [drawW, 0.003, 0.006]),
            materials: [SimpleMaterial(
                color: .white.withAlphaComponent(0.3),
                isMetallic: false)]
        )
        base.position = [originX + drawW/2, baseline, 0.009]
        panel.addChild(base)

        if vm.diagramStyle == "3D" {
            for i in 0..<segments {
                let t   = Float(i) / Float(segments - 1)
                let xp  = t * L
                let M   = vm.bendingMoment(at: xp, posA: posA, L: L)
                let h   = max(abs(M) * scaleY, 0.003)
                let col = UIColor(red: 0.55, green: 0.78,
                                  blue: 1.0, alpha: 0.92)

                let seg = ModelEntity(
                    mesh: .generateBox(
                        size: [L/Float(segments)*scaleX*1.05, h, 0.01]),
                    materials: [SimpleMaterial(color: col,
                                              isMetallic: false)]
                )
                seg.position = [
                    originX + xp * scaleX,
                    baseline - h/2,
                    0.009
                ]
                panel.addChild(seg)
            }
        } else {
            for i in 0..<segments {
                let t1  = Float(i)   / Float(segments)
                let t2  = Float(i+1) / Float(segments)
                let xp1 = t1 * L
                let xp2 = t2 * L
                let M1  = vm.bendingMoment(at: xp1, posA: posA, L: L)
                let M2  = vm.bendingMoment(at: xp2, posA: posA, L: L)
                let x1  = originX + xp1 * scaleX
                let x2  = originX + xp2 * scaleX
                let y1  = baseline - abs(M1) * scaleY
                let y2  = baseline - abs(M2) * scaleY
                drawLineSeg(on: panel, x1: x1, y1: y1,
                            x2: x2, y2: y2,
                            color: .white, z: 0.009)
            }
        }

        panel.position = [0, 0.40, 0]
        return panel
    }

    // ============================================================
    // MARK: - DEFLECTION PANEL
    // ============================================================
    func makeDeflectionPanel() -> ModelEntity {
        let panel = ModelEntity()
        guard vm.supports.count == 2,
              let load = vm.loads.first else { return panel }

        let sorted   = vm.supports.sorted { $0.position < $1.position }
        let posA     = sorted[0].position
        let L        = sorted[1].position - posA
        let segments = 100
        let pw: Float = max(vm.beamLength + 0.15, 0.4)
        let ph: Float = 0.22

        let bg = ModelEntity(
            mesh: .generateBox(size: [pw, ph, 0.008],
                               cornerRadius: 0.01),
            materials: [SimpleMaterial(
                color: UIColor(red: 0.0, green: 0.08,
                               blue: 0.10, alpha: 0.92),
                isMetallic: false)]
        )
        panel.addChild(bg)

        let title = makeLabel("DEFLECTION",
                              color: .cyan, size: 0.020)
        title.position = [-pw/2 + 0.015, ph/2 - 0.028, 0.009]
        panel.addChild(title)

        let defLbl = makeLabel(
            "Max δ = \(String(format: "%.5f", vm.maxDeflection)) mm",
            color: .white, size: 0.017)
        defLbl.position = [-pw/2 + 0.015, ph/2 - 0.052, 0.009]
        panel.addChild(defLbl)

        var maxDef: Float = 0.0001
        for i in 0...segments {
            let xp = Float(i) * L / Float(segments)
            let d  = deflectionAt(xp: xp, L: L,
                                  load: load, posA: posA)
            if abs(d) > maxDef { maxDef = abs(d) }
        }

        let drawW   = pw - 0.06
        let drawH   = ph - 0.09
        let scaleX  = drawW / L
        let scaleY  = drawH / maxDef
        let originX = -pw/2 + 0.03
        let baseline: Float = ph/2 - 0.065

        let base = ModelEntity(
            mesh: .generateBox(size: [drawW, 0.003, 0.006]),
            materials: [SimpleMaterial(
                color: .cyan.withAlphaComponent(0.3),
                isMetallic: false)]
        )
        base.position = [originX + drawW/2, baseline, 0.009]
        panel.addChild(base)

        if vm.diagramStyle == "3D" {
            for i in 0..<segments {
                let t   = Float(i) / Float(segments - 1)
                let xp  = t * L
                let d   = deflectionAt(xp: xp, L: L,
                                       load: load, posA: posA)
                let h   = max(abs(d) * scaleY, 0.003)

                let seg = ModelEntity(
                    mesh: .generateBox(
                        size: [L/Float(segments)*scaleX*1.05, h, 0.01]),
                    materials: [SimpleMaterial(color: .cyan,
                                              isMetallic: false)]
                )
                seg.position = [
                    originX + xp * scaleX,
                    baseline - h/2,
                    0.009
                ]
                panel.addChild(seg)
            }
        } else {
            for i in 0..<segments {
                let t1  = Float(i)   / Float(segments)
                let t2  = Float(i+1) / Float(segments)
                let xp1 = t1 * L
                let xp2 = t2 * L
                let d1  = deflectionAt(xp: xp1, L: L,
                                       load: load, posA: posA)
                let d2  = deflectionAt(xp: xp2, L: L,
                                       load: load, posA: posA)
                let x1  = originX + xp1 * scaleX
                let x2  = originX + xp2 * scaleX
                let y1  = baseline - abs(d1) * scaleY
                let y2  = baseline - abs(d2) * scaleY
                drawLineSeg(on: panel, x1: x1, y1: y1,
                            x2: x2, y2: y2,
                            color: .cyan, z: 0.009)
            }
        }

        panel.position = [0, -(ph/2 + 0.22), 0]
        return panel
    }

    // ── LINE SEGMENT HELPER ───────────────────────────────────
    func drawLineSeg(on parent: ModelEntity,
                     x1: Float, y1: Float,
                     x2: Float, y2: Float,
                     color: UIColor, z: Float) {
        let dx    = x2 - x1
        let dy    = y2 - y1
        let len   = max(sqrt(dx*dx + dy*dy), 0.001)
        let angle = atan2(dy, dx)

        let line = ModelEntity(
            mesh: .generateBox(size: [len, 0.005, 0.006]),
            materials: [SimpleMaterial(color: color,
                                       isMetallic: false)]
        )
        line.position    = [(x1+x2)/2, (y1+y2)/2, z]
        line.orientation = simd_quatf(angle: angle, axis: [0,0,1])
        parent.addChild(line)
    }

    // ── DEFLECTION FORMULA ────────────────────────────────────
    func deflectionAt(xp: Float, L: Float,
                      load: LoadItem, posA: Float) -> Float {
        if load.type == .pointLoad {
            let a = load.position - posA
            let b = L - a
            return xp <= a
                ? xp * b * (L*L - b*b - xp*xp)
                : (L-xp) * a * (L*L - a*a - (L-xp)*(L-xp))
        } else {
            return xp * (L-xp) * (L*L + xp*(L-xp))
        }
    }

    // ── TEXT LABEL HELPER ─────────────────────────────────────
    func makeLabel(_ text: String,
                   color: UIColor,
                   size: CGFloat = 0.028) -> ModelEntity {
        let mesh = MeshResource.generateText(
            text,
            extrusionDepth: 0.001,
            font: .systemFont(ofSize: size),
            containerFrame: .zero,
            alignment: .left,
            lineBreakMode: .byWordWrapping
        )
        return ModelEntity(
            mesh: mesh,
            materials: [SimpleMaterial(color: color,
                                       isMetallic: false)]
        )
    }
}
