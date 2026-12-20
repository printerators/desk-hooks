import Cadova
import Testing
@testable import Hook

/// Reference hook: table 25 + clearance 0.5 = 25.5 between the arms, grip 40, thickness 6, drop 40, opening 25,
/// lip 15, width 25, no rounding. Worked out by hand, from the profile (x away from the table, y up, table
/// underside at y = 0):
///   the arms reach 40 over the table and the spine is 6, so x runs from -40 to the lip's outside at 6 + 25 + 6 = 37
///   y runs from the hook's underside at -40 - 6 = -46 to the top arm's top at 25.5 + 6 = 31.5
///   area = both arms beyond the spine  2 x 40 x 6         = 480
///        + spine  6 x (25.5 + 40 + 12)                    = 465
///        + floor beyond the spine  (6 + 25) x 6           = 186
///        + lip above the floor  6 x 15                    = 90     so 1221 mm², and 1221 x 25 = 30525 mm³
private let reference = HookDimensions(
    tableThickness: 25, clearance: 0.5, gripDepth: 40, thickness: 6,
    hookDrop: 40, hookOpening: 25, lipHeight: 15, width: 25
)

private func evaluate<T: Sendable>(_ dimensions: HookDimensions = reference, _ body: @Sendable @escaping (GeometryEvaluator, BackpackHook) async -> T) async throws -> T {
    try await ModelFileGenerator.evaluate(environment: { _ in }) { evaluator in
        await body(evaluator, BackpackHook(dimensions: dimensions))
    }
}

@Test func `hook has the calculated size and volume and is one solid`() async throws {
    let (bounds, volume, pieces) = try await evaluate { e, hook in
        (await e.bounds(of: hook), await e.measurements(of: hook).volume, await e.components(of: hook).count)
    }
    let box = try #require(bounds)
    #expect(abs(box.minimum.x + 40) < 0.01 && abs(box.maximum.x - 37) < 0.01)
    #expect(abs(box.minimum.y + 46) < 0.01 && abs(box.maximum.y - 31.5) < 0.01)
    #expect(abs(box.size.z - 25) < 0.01)
    #expect(abs(volume - 30525) < 1)
    #expect(pieces == 1)
}

/// From above, over the table, a ray crosses the top arm (31.5 to 25.5), the gap where the table goes, and the bottom
/// arm (0 to -6): the gap is the table thickness plus the clearance.
@Test func `the clamp fits the table plus the clearance`() async throws {
    let ys = try await evaluate { e, hook in
        await e.surfaces(of: hook, from: Vector3D(-20, 100, 12.5), in: .negativeY).map(\.position.y)
    }
    #expect(ys.count == 4)
    #expect(abs(ys[0] - 31.5) < 0.01 && abs(ys[1] - 25.5) < 0.01 && abs(ys[2]) < 0.01 && abs(ys[3] + 6) < 0.01)
}

/// Across the hook, 10 above its floor at -40: in and out of the spine (0 to 6), then the lip (31 to 37), so the
/// strap has 25 between them. With rounding the floor's corners fill in, but higher up the opening is the same.
@Test(arguments: [0.0, 2.0])
private func `the hook has the requested opening`(radius: Double) async throws {
    var dimensions = reference
    dimensions.cornerRadius = radius
    let xs = try await evaluate(dimensions) { e, hook in
        await e.surfaces(of: hook, from: Vector3D(-10, -30, 12.5), in: .positiveX).map(\.position.x)
    }
    #expect(xs.count == 4)
    #expect(abs(xs[2] - xs[1] - 25) < 0.01, "opening \(xs)")
}

/// Rounding softens the outside and the hook, but the inside of the clamp keeps square corners, so a square table
/// edge goes all the way in: just inside the gap, near either arm, a ray from the table side meets the spine at x = 0.
@Test func `rounding keeps the inside of the clamp square`() async throws {
    var dimensions = reference
    dimensions.cornerRadius = 3
    let (nearBottom, nearTop, pieces, volume) = try await evaluate(dimensions) { e, hook in
        (
            await e.surfaces(of: hook, from: Vector3D(-20, 0.2, 12.5), in: .positiveX).first?.position.x,
            await e.surfaces(of: hook, from: Vector3D(-20, 25.3, 12.5), in: .positiveX).first?.position.x,
            await e.components(of: hook).count,
            await e.measurements(of: hook).volume
        )
    }
    #expect(abs((nearBottom ?? -1)) < 0.01)
    #expect(abs((nearTop ?? -1)) < 0.01)
    #expect(pieces == 1)
    #expect(abs(volume - 30525) > 1, "rounding changes the shape")
}

/// The outside corners are rounded by at most 40 % of the thickness, so a large radius on a thin hook can't round the
/// arms away: asking for 5 on a 4 mm hook rounds them by 1.6, and it stays one piece.
@Test func `outside rounding is limited by the thickness`() async throws {
    var thin = reference
    thin.thickness = 4
    thin.cornerRadius = 5
    let pieces = try await evaluate(thin) { e, hook in await e.components(of: hook).count }
    #expect(pieces == 1)
}

/// Every combination of the smallest and largest value of each setting, as the sliders allow them, gives one solid
/// hook with the table gap it asks for.
@Test func `the extremes of every setting give a working hook`() async throws {
    let ranges: [(Double, Double)] = [(10, 60), (0, 2), (20, 100), (3, 12), (10, 120), (10, 60), (5, 50), (10, 60), (0, 5)]
    for bits in 0..<(1 << ranges.count) {
        let v = ranges.indices.map { (bits >> $0) & 1 == 0 ? ranges[$0].0 : ranges[$0].1 }
        let d = HookDimensions(tableThickness: v[0], clearance: v[1], gripDepth: v[2], thickness: v[3], hookDrop: v[4],
                               hookOpening: v[5], lipHeight: v[6], width: v[7], cornerRadius: v[8])
        let (pieces, ys) = try await evaluate(d) { e, hook in
            (await e.components(of: hook).count,
             await e.surfaces(of: hook, from: Vector3D(-d.gripDepth / 2, 500, d.width / 2), in: .negativeY).map(\.position.y))
        }
        #expect(pieces == 1, "\(v) is not one piece")
        #expect(ys.count == 4 && abs(ys[1] - ys[2] - (d.tableThickness + d.clearance)) < 0.01, "\(v): \(ys)")
    }
}
