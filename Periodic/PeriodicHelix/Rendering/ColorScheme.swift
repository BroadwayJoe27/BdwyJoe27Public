import RealityKit

// The colour modes themselves are in Model/Coloring.swift (pure and tested); this is the RealityKit side.

extension RGB {
    var platformColor: SimpleMaterial.Color {
        SimpleMaterial.Color(red: red, green: green, blue: blue, alpha: 1)
    }
}
