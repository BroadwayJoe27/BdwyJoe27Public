import Foundation
import RealityKit

/// Builds one entity per element: a rounded tile with its symbol and atomic number (spec §7).
/// The tile mesh, the text meshes and the materials are made once and shared.
@MainActor
final class ElementEntityFactory {
    static let cornerRadius: Float = 0.08
    static let symbolFontSize: CGFloat = 0.42
    static let numberFontSize: CGFloat = 0.16

    private let tileMesh = MeshResource.generateBox(width: TileMetrics.width, height: TileMetrics.height,
                                                    depth: TileMetrics.depth, cornerRadius: cornerRadius)
    private let collisionShape = ShapeResource.generateBox(width: TileMetrics.width, height: TileMetrics.height,
                                                           depth: TileMetrics.depth)
    private let darkTextMaterial = UnlitMaterial(color: SimpleMaterial.Color(red: 0.06, green: 0.07, blue: 0.10, alpha: 1))
    private let lightTextMaterial = UnlitMaterial(color: SimpleMaterial.Color(red: 0.97, green: 0.97, blue: 0.98, alpha: 1))
    private func textMaterial(on color: RGB) -> UnlitMaterial {
        color.prefersDarkText ? darkTextMaterial : lightTextMaterial
    }
    private var tileMaterials: [RGB: SimpleMaterial] = [:]
    /// A slightly larger, glowing slab behind the selected tile, showing as a coloured edge.
    private let highlight: ModelEntity = {
        let mesh = MeshResource.generateBox(width: TileMetrics.width * 1.12, height: TileMetrics.height * 1.12,
                                            depth: TileMetrics.depth * 0.6, cornerRadius: cornerRadius * 1.4)
        let edge = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: SimpleMaterial.Color(red: 1, green: 0.36, blue: 0.54, alpha: 1))])
        edge.name = "highlight"
        return edge
    }()
    private var symbolMeshes: [String: MeshResource] = [:]
    private var numberMeshes: [Int: MeshResource] = [:]

    /// Generates every text mesh up front, so changing layout never regenerates text.
    init(elements: [Element]) {
        let symbolFont = MeshResource.Font.systemFont(ofSize: Self.symbolFontSize, weight: .bold)
        let numberFont = MeshResource.Font.systemFont(ofSize: Self.numberFontSize, weight: .semibold)
        for element in elements {
            symbolMeshes[element.symbol] = MeshResource.generateText(element.symbol, extrusionDepth: 0.005, font: symbolFont)
            numberMeshes[element.number] = MeshResource.generateText(String(element.number), extrusionDepth: 0.005, font: numberFont)
        }
    }

    /// One shared material per colour, so tiles of a colour batch together (spec §9).
    func tileMaterial(for color: RGB) -> SimpleMaterial {
        if let material = tileMaterials[color] { return material }
        let material = SimpleMaterial(color: color.platformColor, roughness: 0.55, isMetallic: false)
        tileMaterials[color] = material
        return material
    }

    func makeEntity(for element: Element, color: RGB) -> ModelEntity {
        let tile = ModelEntity(mesh: tileMesh, materials: [tileMaterial(for: color)])
        tile.name = Self.entityName(for: element)
        tile.components.set(InputTargetComponent())
        tile.components.set(CollisionComponent(shapes: [collisionShape]))

        let front = TileMetrics.depth / 2 + 0.001
        if let mesh = symbolMeshes[element.symbol] {
            let symbol = ModelEntity(mesh: mesh, materials: [textMaterial(on: color)])
            symbol.name = Self.textName
            let b = mesh.bounds
            symbol.position = [-b.center.x, -0.06 - b.center.y, front]
            tile.addChild(symbol)
        }
        if let mesh = numberMeshes[element.number] {
            let number = ModelEntity(mesh: mesh, materials: [textMaterial(on: color)])
            number.name = Self.textName
            let b = mesh.bounds, inset: Float = 0.09
            number.position = [-TileMetrics.width / 2 + inset - b.min.x, TileMetrics.height / 2 - inset - b.max.y, front]
            tile.addChild(number)
        }
        if Aufbau.isException(element), let mesh = markMesh {
            let mark = ModelEntity(mesh: mesh, materials: [textMaterial(on: color)])
            mark.name = Self.markName
            mark.position = [TileMetrics.width / 2 - 0.07, TileMetrics.height / 2 - 0.07, front]
            mark.isEnabled = false
            tile.addChild(mark)
        }
        return tile
    }

    /// A small triangle for the top right corner, its right angle at the origin.
    private let markMesh: MeshResource? = {
        var descriptor = MeshDescriptor(name: "exceptionMark")
        descriptor.positions = MeshBuffer([SIMD3<Float>(0, 0, 0), [-0.2, 0, 0], [0, -0.2, 0]])
        descriptor.normals = MeshBuffer(Array(repeating: SIMD3<Float>(0, 0, 1), count: 3))
        descriptor.primitives = .triangles([0, 1, 2])
        return try? MeshResource.generate(from: [descriptor])
    }()

    /// Shows or hides a tile's mark, if it has one: the element's real ground state breaks the filling order.
    func setMark(shown: Bool, on tile: ModelEntity) {
        tile.children.first { $0.name == Self.markName }?.isEnabled = shown
    }

    /// Recolours a tile, switching its labels between dark and light text to stay readable.
    func setColor(_ color: RGB, on tile: ModelEntity) {
        tile.model?.materials = [tileMaterial(for: color)]
        let text = textMaterial(on: color)
        for case let label as ModelEntity in tile.children where label.name == Self.textName || label.name == Self.markName {
            label.model?.materials = [text]
        }
    }

    static let textName = "label"
    static let markName = "exceptionMark"

    func addHighlight(to tile: ModelEntity) {
        highlight.position = [0, 0, -TileMetrics.depth * 0.15]
        tile.addChild(highlight)
    }

    func removeHighlight(from tile: ModelEntity) {
        if highlight.parent === tile { highlight.removeFromParent() }
    }

    nonisolated static let entityNamePrefix = "element-"

    static func entityName(for element: Element) -> String { entityNamePrefix + String(element.number) }

    nonisolated static func atomicNumber(fromEntityName name: String) -> Int? {
        guard name.hasPrefix(entityNamePrefix) else { return nil }
        return Int(name.dropFirst(entityNamePrefix.count))
    }
}
