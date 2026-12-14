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
    private let textMaterial = UnlitMaterial(color: SimpleMaterial.Color(red: 0.06, green: 0.07, blue: 0.10, alpha: 1))
    private var tileMaterials: [RGB: SimpleMaterial] = [:]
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
            let symbol = ModelEntity(mesh: mesh, materials: [textMaterial])
            let b = mesh.bounds
            symbol.position = [-b.center.x, -0.06 - b.center.y, front]
            tile.addChild(symbol)
        }
        if let mesh = numberMeshes[element.number] {
            let number = ModelEntity(mesh: mesh, materials: [textMaterial])
            let b = mesh.bounds, inset: Float = 0.09
            number.position = [-TileMetrics.width / 2 + inset - b.min.x, TileMetrics.height / 2 - inset - b.max.y, front]
            tile.addChild(number)
        }
        return tile
    }

    func setColor(_ color: RGB, on tile: ModelEntity) {
        tile.model?.materials = [tileMaterial(for: color)]
    }

    static func entityName(for element: Element) -> String { "element-\(element.number)" }
}
