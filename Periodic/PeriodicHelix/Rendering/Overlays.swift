import Foundation
import RealityKit

/// The filling path (spec §6.8): a thin tube through the tiles in order of atomic number, drawn as
/// 117 short cylinders that follow the tiles, so it stays on them through a morph.
@MainActor
final class FillingPathRenderer {
    let entity = Entity()
    private var segments: [ModelEntity] = []
    static let radius: Float = 0.045
    static let color = SimpleMaterial.Color(red: 1, green: 0.36, blue: 0.54, alpha: 1)

    init(count: Int) {
        entity.name = "filling-path"
        let mesh = MeshResource.generateCylinder(height: 1, radius: Self.radius)
        let material = UnlitMaterial(color: Self.color)
        for i in 0..<max(count - 1, 0) {
            let segment = ModelEntity(mesh: mesh, materials: [material])
            segment.name = "path-\(i + 1)"
            segments.append(segment)
            entity.addChild(segment)
        }
        entity.isEnabled = false
    }

    /// Lays segment i from tile i to tile i + 1, showing the segments up to element `z`.
    func update(positions: [SIMD3<Float>], current z: Int) {
        for (i, segment) in segments.enumerated() where i + 1 < positions.count {
            segment.isEnabled = i + 1 < z
            guard segment.isEnabled else { continue }
            let a = positions[i], b = positions[i + 1]
            let length = simd_distance(a, b)
            guard length > 1e-5 else { segment.isEnabled = false; continue }
            segment.position = (a + b) / 2
            segment.orientation = simd_quatf(from: [0, 1, 0], to: (b - a) / length)
            segment.scale = [1, length, 1]
        }
    }
}

/// Builds and caches the guides for each layout (spec §6.9): translucent shell spheres, faint lines
/// and labels that turn to face the camera.
@MainActor
final class GuideRenderer {
    let entity = Entity()
    private var built: [String: Entity] = [:]
    private var labelMeshes: [String: (mesh: MeshResource, center: SIMD3<Float>)] = [:]

    static let lineRadius: Float = 0.018
    static let labelFontSize: CGFloat = 0.34

    /// Guide colours for light and dark backgrounds. On black the same shells add up to a solid glow, so
    /// they are fainter there, and the lines and labels lighter.
    private struct Palette {
        let line, label, shell: SimpleMaterial.Color
        let lineOpacity, shellOpacity: Float

        static let light = Palette(line: .init(red: 0.53, green: 0.56, blue: 0.63, alpha: 1),
                                   label: .init(red: 0.40, green: 0.43, blue: 0.50, alpha: 1),
                                   shell: .init(red: 0.54, green: 0.63, blue: 0.82, alpha: 1),
                                   lineOpacity: 0.45, shellOpacity: 0.06)
        static let dark = Palette(line: .init(red: 0.62, green: 0.67, blue: 0.78, alpha: 1),
                                  label: .init(red: 0.80, green: 0.84, blue: 0.92, alpha: 1),
                                  shell: .init(red: 0.54, green: 0.63, blue: 0.82, alpha: 1),
                                  lineOpacity: 0.45, shellOpacity: 0.012)
    }

    private var palette = Palette.light

    /// Translucent and not written to the depth buffer, so shells don't hide the lines and tiles inside them.
    private static func translucent(_ color: SimpleMaterial.Color, opacity: Float) -> UnlitMaterial {
        var material = UnlitMaterial(color: color)
        material.blending = .transparent(opacity: .init(floatLiteral: opacity))
        material.writesDepth = false
        return material
    }
    private var lineMaterial: UnlitMaterial { Self.translucent(palette.line, opacity: palette.lineOpacity) }
    private var shellMaterial: UnlitMaterial { Self.translucent(palette.shell, opacity: palette.shellOpacity) }
    private var labelMaterial: UnlitMaterial { UnlitMaterial(color: palette.label) }

    /// Switches palette. Built guides are dropped and made again when next shown; call `show(for:)` after.
    func setDark(_ dark: Bool) {
        palette = dark ? .dark : .light
        for group in built.values { group.removeFromParent() }
        built = [:]
    }

    init() {
        entity.name = "guides"
    }

    /// Shows the guides for `layout`, or none.
    func show(for layout: (any TableLayout)?) {
        for child in built.values { child.isEnabled = false }
        guard let layout, let guides = guides(for: layout) else { return }
        guides.isEnabled = true
    }

    /// Builds a layout's guides ahead of time, hidden, so the first switch to it doesn't stutter.
    func prepare(for layout: any TableLayout) {
        _ = guides(for: layout)
    }

    private func guides(for layout: any TableLayout) -> Entity? {
        if let cached = built[layout.id] { return cached }
        guard let set = GuideGeometry.guides(for: layout) else { return nil }
        let group = Entity()
        group.name = "guides-\(layout.id)"
        let shellMaterial = shellMaterial
        for radius in set.sphereRadii {
            group.addChild(ModelEntity(mesh: .generateSphere(radius: radius), materials: [shellMaterial]))
        }
        let tube = TubeMesh(polylines: set.lines, radius: Self.lineRadius)
        if !tube.isEmpty, let mesh = Self.mesh(from: tube) {
            group.addChild(ModelEntity(mesh: mesh, materials: [lineMaterial]))
        }
        let labelMaterial = labelMaterial
        for label in set.labels {
            group.addChild(makeLabel(label, material: labelMaterial))
        }
        group.isEnabled = false
        entity.addChild(group)
        built[layout.id] = group
        return group
    }

    private static func mesh(from tube: TubeMesh) -> MeshResource? {
        var descriptor = MeshDescriptor(name: "guide-lines")
        descriptor.positions = MeshBuffers.Positions(tube.positions)
        descriptor.normals = MeshBuffers.Normals(tube.normals)
        descriptor.primitives = .triangles(tube.indices)
        return try? MeshResource.generate(from: [descriptor])
    }

    /// A text label centred on its point, always turned toward the camera.
    private func makeLabel(_ label: GuideSet.Label, material: UnlitMaterial) -> Entity {
        let anchor = Entity()
        anchor.position = label.position
        anchor.components.set(BillboardComponent())
        let (mesh, center) = labelMesh(label.text)
        let text = ModelEntity(mesh: mesh, materials: [material])
        text.position = -center
        anchor.addChild(text)
        return anchor
    }

    private func labelMesh(_ text: String) -> (mesh: MeshResource, center: SIMD3<Float>) {
        if let cached = labelMeshes[text] { return cached }
        let mesh = MeshResource.generateText(text, extrusionDepth: 0.002,
                                             font: .systemFont(ofSize: Self.labelFontSize, weight: .semibold))
        let entry = (mesh, mesh.bounds.center)
        labelMeshes[text] = entry
        return entry
    }
}
