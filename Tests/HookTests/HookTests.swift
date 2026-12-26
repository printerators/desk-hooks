import Cadova
import Foundation
import Testing
@testable import Hook

/// Reference hook: table 25 + clearance 0.5 = 25.5 between the arms, grip 40, thickness 6, drop 40, opening 25,
/// lip 15, width 25, no rounding. The spine and the hook are 1.5 × 6 = 9 thick. Worked out by hand, from the profile
/// (x away from the table, y up, table underside at y = 0):
///   the bend's inside radius is half the opening, 12.5, so the hook's bottom is a semicircle centred at x = 9 + 12.5
///   = 21.5, y = -40 + 12.5 = -27.5, with an outside radius of 12.5 + 9 = 21.5
///   x runs from the arms' tips at -40 to the lip's outside at 9 + 25 + 9 = 43
///   y runs from the hook's underside at -40 - 9 = -49 to the top arm's top at 25.5 + 6 = 31.5
///   the brace is min(40 / 2, 3 × 6, 40 - 6 - 12.5) = 18
///   area = both arms, out to the spine's outside  2 × 49 × 6                       = 588
///        + spine from -27.5 to 31.5, less the arms  9 × 59 - 2 × 9 × 6             = 423
///        + lip from -27.5 to -25  9 × 2.5                                         = 22.5
///        + the U  π (21.5² - 12.5²) / 2                                           = 480.67
///        + the brace  18² (1 - π / 4)                                             = 69.53
///        - the two reliefs, each three quarters of a circle of radius 1  1.5 π     = 4.71
///   so 1578.99 mm², and × 25 = 39474.7 mm³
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
    #expect(abs(box.minimum.x + 40) < 0.01 && abs(box.maximum.x - 43) < 0.01, "\(box)")
    #expect(abs(box.minimum.y + 49) < 0.01 && abs(box.maximum.y - 31.5) < 0.01, "\(box)")
    #expect(abs(box.size.z - 25) < 0.01)
    // Circles are made of straight segments, so the volume is a little less than the exact one
    #expect(abs(volume - 39474.7) < 39474.7 * 0.003, "\(volume)")
    #expect(pieces == 1)
}

/// From above, over the table, a ray crosses the top arm (31.5 to 25.5), the gap where the table goes, and the bottom
/// arm (0 to -6): the gap is the table thickness plus the clearance.
@Test func `the clamp fits the table plus the clearance`() async throws {
    let ys = try await evaluate { e, hook in
        await e.surfaces(of: hook, from: Vector3D(-30, 100, 12.5), in: .negativeY).map(\.position.y)
    }
    #expect(ys.count == 4)
    #expect(abs(ys[0] - 31.5) < 0.01 && abs(ys[1] - 25.5) < 0.01 && abs(ys[2]) < 0.01 && abs(ys[3] + 6) < 0.01, "\(ys)")
}

/// Across the hook at -27.25, where the walls are straight, between the bend's centre at -27.5 and the lip's top at
/// -25, below its 2 mm rounding: in and out of the spine (0 to 9), then the lip (34 to 43). The strap has the 25 between
/// them, and the spine and lip are 1.5 times the 6 mm thickness.
@Test(arguments: [0.0, 2.0])
private func `the hook has the requested opening and a thicker spine`(radius: Double) async throws {
    var dimensions = reference
    dimensions.cornerRadius = radius
    let xs = try await evaluate(dimensions) { e, hook in
        await e.surfaces(of: hook, from: Vector3D(-10, -27.25, 12.5), in: .positiveX).map(\.position.x)
    }
    #expect(xs.count == 4)
    #expect(abs(xs[0]) < 0.01 && abs(xs[1] - 9) < 0.01, "spine \(xs)")
    #expect(abs(xs[2] - xs[1] - 25) < 0.01, "opening \(xs)")
}

/// Straight down through the middle of the U, at x = 21.5: the strap rests at the hook drop, 40 under the table, and
/// the bottom under it is 9 thick, like the spine.
@Test func `the strap rests at the hook drop on a thick bottom`() async throws {
    let ys = try await evaluate { e, hook in
        await e.surfaces(of: hook, from: Vector3D(21.5, 100, 12.5), in: .negativeY).map(\.position.y)
    }
    #expect(ys.count == 2)
    #expect(abs(ys[0] + 40) < 0.01 && abs(ys[1] + 49) < 0.05, "\(ys)")
}

/// 2.5 below the bend's centre, at y = -30, the inside of the U is round: a circle of 12.5 around (21.5, -27.5) meets
/// y = -30 at 21.5 ± √(12.5² - 2.5²) = 21.5 ± 12.25, so the opening there is 24.49, where a hook with a flat floor and
/// square corners would still be 25. The outside, a circle of 21.5 around the same centre, is 9 further out on each side.
@Test func `the bottom of the hook is a U, without corners`() async throws {
    let xs = try await evaluate { e, hook in
        await e.surfaces(of: hook, from: Vector3D(-10, -30, 12.5), in: .positiveX).map(\.position.x)
    }
    let inside = (12.5 * 12.5 - 2.5 * 2.5).squareRoot(), outside = (21.5 * 21.5 - 2.5 * 2.5).squareRoot()
    #expect(xs.count == 4, "\(xs)")
    #expect(abs(xs[0] - (21.5 - outside)) < 0.05 && abs(xs[3] - (21.5 + outside)) < 0.05, "outside \(xs)")
    #expect(abs(xs[1] - (21.5 - inside)) < 0.05 && abs(xs[2] - (21.5 + inside)) < 0.05, "inside \(xs)")
}

/// The brace is a fillet of 18 under the bottom arm: a circle of 18 around (-18, -24). 10 under the table it reaches
/// out from the spine to x = -18 + √(18² - 14²) = -6.69, and nothing is there beyond the brace.
@Test func `a brace ties the bottom arm to the spine`() async throws {
    let xs = try await evaluate { e, hook in
        await e.surfaces(of: hook, from: Vector3D(-30, -10, 12.5), in: .positiveX).map(\.position.x)
    }
    #expect(xs.count == 2)
    #expect(abs(xs[0] - (-18 + (18.0 * 18 - 14 * 14).squareRoot())) < 0.05, "\(xs)")
    #expect(abs(xs[1] - 9) < 0.01, "and on through the spine: \(xs)")
}

/// A square table edge goes all the way in: just beyond the reliefs and their lips, rounded by 0.4, so 1.4 from either
/// arm at most, a ray from the table side meets the spine at x = 0, with or without rounding. In the corners themselves the relief, a circle of 1, leaves room:
/// half a millimetre above the bottom arm the ray meets it √(1 - 0.5²) = 0.87 into the spine.
@Test(arguments: [0.0, 3.0])
private func `the clamp's inside stays square, with a relief in each corner`(radius: Double) async throws {
    var dimensions = reference
    dimensions.cornerRadius = radius
    let (nearBottom, nearTop, inCorner, pieces) = try await evaluate(dimensions) { e, hook in
        (
            await e.surfaces(of: hook, from: Vector3D(-20, 1.5, 12.5), in: .positiveX).first?.position.x,
            await e.surfaces(of: hook, from: Vector3D(-20, 24, 12.5), in: .positiveX).first?.position.x,
            await e.surfaces(of: hook, from: Vector3D(-20, 0.5, 12.5), in: .positiveX).first?.position.x,
            await e.components(of: hook).count
        )
    }
    #expect(abs(nearBottom ?? -1) < 0.01)
    #expect(abs(nearTop ?? -1) < 0.01)
    #expect(abs((inCorner ?? -1) - 0.75.squareRoot()) < 0.05, "\(String(describing: inCorner))")
    #expect(pieces == 1)
}

/// A 0.6 chamfer bevels the edges of both flat faces at 45°: 0.3 in from the top arm's top face, a ray across the
/// width meets the hook 0.6 - 0.3 = 0.3 from each face, at 0.3 and 24.7, where without it the hook runs from 0 to 25.
/// The outline seen from above is unchanged, and it stays one solid.
@Test func `the edges of the flat faces are chamfered`() async throws {
    var dimensions = reference
    dimensions.edgeChamfer = 0.6
    let (zs, bounds, pieces) = try await evaluate(dimensions) { e, hook in
        (await e.surfaces(of: hook, from: Vector3D(-30, 31.2, -10), in: .positiveZ).map(\.position.z),
         await e.bounds(of: hook), await e.components(of: hook).count)
    }
    #expect(zs.count == 2)
    #expect(abs(zs[0] - 0.3) < 0.01 && abs(zs[1] - 24.7) < 0.01, "\(zs)")
    let box = try #require(bounds)
    #expect(abs(box.minimum.x + 40) < 0.01 && abs(box.maximum.x - 43) < 0.01 && abs(box.size.z - 25) < 0.01, "\(box)")
    #expect(pieces == 1)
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

/// Every combination of the smallest and largest value of each setting, as the sliders allow them, with the page's
/// 0.6 chamfer, gives one solid hook with the table gap it asks for. The gap is measured three quarters of the way along the arms, beyond the brace,
/// which reaches half way at most.
@Test func `the extremes of every setting give a working hook`() async throws {
    let ranges: [(Double, Double)] = [(10, 60), (0, 2), (20, 100), (3, 12), (10, 120), (10, 60), (5, 50), (10, 60), (0, 5)]
    for bits in 0..<(1 << ranges.count) {
        let v = ranges.indices.map { (bits >> $0) & 1 == 0 ? ranges[$0].0 : ranges[$0].1 }
        let d = HookDimensions(tableThickness: v[0], clearance: v[1], gripDepth: v[2], thickness: v[3], hookDrop: v[4],
                               hookOpening: v[5], lipHeight: v[6], width: v[7], cornerRadius: v[8], edgeChamfer: 0.6)
        let (pieces, ys) = try await evaluate(d) { e, hook in
            (await e.components(of: hook).count,
             await e.surfaces(of: hook, from: Vector3D(-d.gripDepth * 0.75, 500, d.width / 2), in: .negativeY).map(\.position.y))
        }
        #expect(pieces == 1, "\(v) is not one piece")
        #expect(ys.count == 4 && abs(ys[1] - ys[2] - (d.tableThickness + d.clearance)) < 0.01, "\(v): \(ys)")
    }
}
