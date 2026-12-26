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
    /// Bevel along the edges of both flat faces: the one on the print bed and the top one
    public var edgeChamfer: Double

    public init(
        tableThickness: Double, clearance: Double, gripDepth: Double, thickness: Double,
        hookDrop: Double, hookOpening: Double, lipHeight: Double, width: Double, cornerRadius: Double = 0,
        edgeChamfer: Double = 0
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
        self.edgeChamfer = edgeChamfer
    }
}

/// A hook that clamps over the edge of a table, with a U-shaped hook below it for a backpack strap.
///
/// It is drawn as a side profile and extruded to its width, so it prints lying flat with the layer lines running
/// along the hook. In the profile x runs away from the table, with the table's edge at x = 0 and the table to the
/// left, and y runs up, with the underside of the table at y = 0.
///
/// It is shaped for the load. The weight hangs in the hook, beside the spine, so the spine below the clamp, the bend
/// of the hook and the root of the bottom arm all carry the weight times that offset, while the top arm and the lip
/// carry little. So:
/// - the spine and the hook are 1.5 times the thickness;
/// - the hook's bottom is a U, its inside rounded by up to half the opening and its outside concentric with it, with
///   no corner where it bends;
/// - a brace under the bottom arm, a concave fillet, ties it to the spine;
/// - the clamp's two inside corners have a small round relief instead of a sharp corner, which is where a crack
///   would start. A square table edge still goes all the way in.
///
/// The edges of both flat faces can be chamfered, so none is sharp in the hand, and the one on the print bed hides the
/// first layer's squashed-out edge.
public struct BackpackHook: Geometry3D {
    var dimensions: HookDimensions

    /// The spine and the hook, which carry the weight, are this many times the thickness
    public static let loadPathFactor = 1.5
    /// The brace under the bottom arm reaches at most this many times the thickness along the arm and down the spine
    public static let braceFactor = 3.0

    public init(dimensions: HookDimensions) {
        self.dimensions = dimensions
    }

    var hookThickness: Double { dimensions.thickness * Self.loadPathFactor }
    /// Inside radius of the hook's bottom: half the opening, so it is a U, unless the lip is lower than that or the
    /// bend would reach the bottom arm
    var bendRadius: Double {
        let d = dimensions
        return max(0.5, min(d.hookOpening / 2, d.lipHeight, d.hookDrop - d.thickness))
    }
    /// Size of the brace under the bottom arm: as long as half the arm and as tall as the spine has room for
    var braceSize: Double {
        let d = dimensions
        return min(d.gripDepth / 2, d.thickness * Self.braceFactor, d.hookDrop - d.thickness - bendRadius)
    }
    /// Radius of the round reliefs in the clamp's inside corners
    var reliefRadius: Double { min(1, dimensions.thickness / 4) }
    /// Radius that rounds the lips the reliefs leave, and any other corner that is still sharp
    public static let reliefLipRadius = 0.4

    public var body: any Geometry3D {
        let d = dimensions
        let t = d.thickness
        let s = hookThickness
        let grip = d.gripDepth
        let gap = d.tableThickness + d.clearance                     // room between the arms
        let opening = d.hookOpening
        let floorTop = -d.hookDrop                                  // where the strap rests
        let r = bendRadius, outerR = r + s
        let centreY = floorTop + r                                  // the bend's centres, and where the walls go straight
        let left = s + r, right = s + opening - r                   // the bend's centres, on each side of the floor
        let straight = right - left                                 // flat floor between the bend's two halves
        let lipTop = floorTop + d.lipHeight
        let brace = braceSize
        let relief = reliefRadius
        // Rounding an outside corner by half the thickness would round the arms away from both sides, so the
        // outside radius stops at 40 % of it
        let outer = min(d.cornerRadius, t * 0.4)
        let inner = d.cornerRadius

        Rectangle(x: grip + s, y: t)                                // top arm, over the table
            .translated(x: -grip, y: gap)
            .adding {
                Rectangle(x: grip + s, y: t)                        // bottom arm, under the table
                    .translated(x: -grip, y: -t)
                Rectangle(x: s, y: gap + t - centreY)               // spine, down to where the hook bends
                    .translated(y: centreY)
                Rectangle(x: s, y: lipTop - centreY)                // lip, up from where the hook bends
                    .translated(x: s + opening, y: centreY)
                // The bottom of the hook: the outside of the U, below the bend's centres
                Circle(radius: outerR).translated(x: left, y: centreY)
                    .adding {
                        Circle(radius: outerR).translated(x: right, y: centreY)
                        if straight > 0 {
                            Rectangle(x: straight, y: outerR).translated(x: left, y: centreY - outerR)
                        }
                    }
                    .intersecting {
                        Rectangle(x: 2 * s + opening, y: outerR).translated(y: centreY - outerR)
                    }
                // The brace under the bottom arm: a square in the corner less a circle, leaving a concave fillet
                if brace > 0.5 {
                    Rectangle(x: brace, y: brace)
                        .translated(x: -brace, y: -t - brace)
                        .subtracting {
                            Circle(radius: brace).translated(x: -brace, y: -t - brace)
                        }
                }
            }
            .subtracting {
                // The inside of the hook: straight walls above the bend's centres, a rounded bottom below them
                Rectangle(x: opening, y: max(lipTop, centreY) - centreY + 1)
                    .translated(x: s, y: centreY)
                Circle(radius: r).translated(x: left, y: centreY)
                Circle(radius: r).translated(x: right, y: centreY)
                if straight > 0 {
                    Rectangle(x: straight, y: r + 0.01).translated(x: left, y: floorTop)
                }
            }
            .rounded(
                insideRadius: inner > 0 ? inner : nil,
                outsideRadius: outer > 0 ? outer : nil
            )
            .subtracting {
                // The table itself, so the inside of the clamp keeps its square corners after rounding, and a round
                // relief in each of those corners
                Rectangle(x: grip + 1, y: gap)
                    .translated(x: -grip - 1)
                Circle(radius: relief)
                Circle(radius: relief).translated(y: gap)
            }
            // The reliefs leave a sharp lip where they meet the clamp's faces: round it off, so it prints cleanly and the
            // chamfer has no sliver to leave behind. Corners already rounded by more are not changed.
            .rounded(outsideRadius: Self.reliefLipRadius)
            .extruded(
                height: d.width,
                topEdge: d.edgeChamfer > 0 ? .chamfer(depth: d.edgeChamfer) : nil,
                bottomEdge: d.edgeChamfer > 0 ? .chamfer(depth: d.edgeChamfer) : nil
            )
    }
}
