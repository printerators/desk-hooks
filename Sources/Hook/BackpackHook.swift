import Cadova

/// Measurements of a hook. All values are in millimetres.
public struct HookDimensions: Sendable, Equatable {
    /// Thickness of the tabletop the hook clamps onto
    public var tableThickness: Double
    /// Extra room between the two arms of the clamp, so it slides onto the table
    public var clearance: Double
    /// How far the clamp reaches over the table, above and below it
    public var gripDepth: Double
    /// Thickness of the printed material everywhere: arms, spine, hook and lip
    public var thickness: Double
    /// From the underside of the table down to the floor of the hook, where the strap rests
    public var hookDrop: Double
    /// Room between the spine and the lip, for the strap
    public var hookOpening: Double
    /// How far the lip rises above the floor of the hook, so the strap can't slide off
    public var lipHeight: Double
    /// Width of the hook, which is the height it prints at
    public var width: Double
    /// Radius of the rounded corners. The inside of the clamp stays square, so it seats on a square table edge.
    public var cornerRadius: Double

    public init(
        tableThickness: Double, clearance: Double, gripDepth: Double, thickness: Double,
        hookDrop: Double, hookOpening: Double, lipHeight: Double, width: Double, cornerRadius: Double = 0
    ) {
        self.tableThickness = tableThickness
        self.clearance = clearance
        self.gripDepth = gripDepth
        self.thickness = thickness
        self.hookDrop = hookDrop
        self.hookOpening = hookOpening
        self.lipHeight = lipHeight
        self.width = width
        self.cornerRadius = cornerRadius
    }
}

/// A hook that clamps over the edge of a table, with a J-shaped hook below it for a backpack strap.
///
/// It is drawn as a side profile and extruded to its width, so it prints lying flat with the layer lines running
/// along the hook. In the profile x runs away from the table, with the table's edge at x = 0 and the table to the
/// left, and y runs up, with the underside of the table at y = 0.
public struct BackpackHook: Geometry3D {
    var dimensions: HookDimensions

    public init(dimensions: HookDimensions) {
        self.dimensions = dimensions
    }

    public var body: any Geometry3D {
        let t = dimensions.thickness
        let grip = dimensions.gripDepth
        let gap = dimensions.tableThickness + dimensions.clearance   // room between the arms
        let drop = dimensions.hookDrop
        let opening = dimensions.hookOpening
        let floorTop = -drop                                         // where the strap rests
        // Rounding an outside corner by half the thickness would round the arms away from both sides, so the
        // outside radius stops at 40 % of it
        let outer = min(dimensions.cornerRadius, t * 0.4)
        let inner = dimensions.cornerRadius

        Rectangle(x: grip + t, y: t)                                  // top arm, over the table
            .translated(x: -grip, y: gap)
            .adding {
                Rectangle(x: grip + t, y: t)                          // bottom arm, under the table
                    .translated(x: -grip, y: -t)
                Rectangle(x: t, y: gap + drop + 2 * t)                // spine, down the outside of the table edge
                    .translated(y: floorTop - t)
                Rectangle(x: 2 * t + opening, y: t)                   // floor of the hook
                    .translated(y: floorTop - t)
                Rectangle(x: t, y: t + dimensions.lipHeight)          // lip
                    .translated(x: t + opening, y: floorTop - t)
            }
            .rounded(
                insideRadius: inner > 0 ? inner : nil,
                outsideRadius: outer > 0 ? outer : nil
            )
            .subtracting {
                // The table itself, so the inside of the clamp keeps its square corners after rounding
                Rectangle(x: grip + 1, y: gap)
                    .translated(x: -grip - 1)
            }
            .extruded(height: dimensions.width)
    }
}
