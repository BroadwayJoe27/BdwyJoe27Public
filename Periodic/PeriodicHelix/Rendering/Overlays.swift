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
    static let lineColor = SimpleMaterial.Color(red: 0.53, green: 0.56, blue: 0.63, alpha: 1)
    static let sphereColor = SimpleMaterial.Color(red: 0.54, green: 0.63, blue: 0.82, alpha: 1)
    static let labelFontSize: CGFloat = 0.34

    private lazy var lineMaterial: UnlitMaterial = {
        var material = UnlitMaterial(color: Self.lineColor)
        material.blending = .transparent(opacity: .init(floatLiteral: 0.45))
        material.writesDepth = false
        return material
    }()
    private lazy var sphereMaterial: UnlitMaterial = {
        var material = UnlitMaterial(color: Self.sphereColor)
        material.blending = .transparent(opacity: .init(floatLiteral: 0.06))
        material.writesDepth = false   // translucent shells must not hide the lines and tiles inside them
        return material
    }()
    private lazy var labelMaterial = UnlitMaterial(color: Self.lineColor)

    init() {
        entity.name = "guides"
    }

    /// Shows the guides for `layout`, or none.
    func show(for layout: (any TableLayout)?) {
        for child in built.values { child.isEnabled = false }
        guard let layout, let guides = guides(for: layout) else { return }
        guides.isEnabled = true
    }

    private func guides(for layout: any TableLayout) -> Entity? {
        if let cached = built[layout.id] { return cached }
        guard let set = GuideGeometry.guides(for: layout) else { return nil }
        let group = Entity()
        group.name = "guides-\(layout.id)"
        for radius in set.sphereRadii {
            group.addChild(ModelEntity(mesh: .generateSphere(radius: radius), materials: [sphereMaterial]))
        }
        let tube = TubeMesh(polylines: set.lines, radius: Self.lineRadius)
        if !tube.isEmpty, let mesh = Self.mesh(from: tube) {
            group.addChild(ModelEntity(mesh: mesh, materials: [lineMaterial]))
        }
        for label in set.labels {
            group.addChild(makeLabel(label))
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
    private func makeLabel(_ label: GuideSet.Label) -> Entity {
        let anchor = Entity()
        anchor.position = label.position
        anchor.components.set(BillboardComponent())
        let (mesh, center) = labelMesh(label.text)
        let text = ModelEntity(mesh: mesh, materials: [labelMaterial])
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
