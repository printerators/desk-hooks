import Cadova
import Hook

await Project(options: .format3D(.stl)) {
    Metadata(
        title: "Backpack hook",
        description: "A hook that clamps over the edge of a table, for hanging a backpack or a bag.",
        license: "MIT"
    )

    @Parameter("Table thickness", in: 10...60, step: 0.5, unit: "mm", description: "Measure the tabletop at its edge")
    var tableThickness = 25.0

    @Parameter("Clearance", in: 0...2, step: 0.1, unit: "mm", description: "Extra room between the arms, so the hook slides onto the table. Less makes it grip tighter.")
    var clearance = 0.5

    @Parameter("Grip depth", in: 20...100, step: 1, unit: "mm", description: "How far the arms reach over and under the table. Longer holds steadier.")
    var gripDepth = 40.0

    @Parameter("Hook drop", in: 10...120, step: 1, unit: "mm", description: "From the underside of the table down to where the strap rests")
    var hookDrop = 40.0

    @Parameter("Hook opening", in: 10...60, step: 1, unit: "mm", description: "Room for the strap or handle between the spine and the lip")
    var hookOpening = 25.0

    @Parameter("Lip height", in: 5...50, step: 1, unit: "mm", description: "How far the tip rises, so the strap can't slide off")
    var lipHeight = 15.0

    @Parameter("Thickness", in: 3...12, step: 0.5, unit: "mm", description: "Thickness of the printed material. Thicker holds more weight.")
    var thickness = 6.0

    @Parameter("Width", in: 10...60, step: 1, unit: "mm", description: "How wide the hook is. It prints lying flat, so this is its print height.")
    var width = 25.0

    @Parameter("Corner radius", in: 0...5, step: 0.5, unit: "mm", description: "Rounds the corners. The inside of the clamp stays square to sit on the table edge.")
    var cornerRadius = 2.0

    await Model("hook") {
        Metadata(title: "Backpack hook", description: "Clamps over a table edge. Print it lying flat, as it is in the file.")
        BackpackHook(dimensions: HookDimensions(
            tableThickness: tableThickness, clearance: clearance, gripDepth: gripDepth, thickness: thickness,
            hookDrop: hookDrop, hookOpening: hookOpening, lipHeight: lipHeight, width: width, cornerRadius: cornerRadius,
            edgeChamfer: 0.6
        ))
    }
}
