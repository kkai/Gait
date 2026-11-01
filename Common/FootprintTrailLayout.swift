import CoreGraphics
import Foundation

/// Where each footprint sits. Pure geometry: no SwiftUI, no rendering.
///
/// This is deliberately a separate value type from the view that draws it, for
/// two reasons. The placement rules can be unit-tested as numbers rather than
/// pixels; and Pro's diagnostic encoding — the part that makes health-adjacent
/// claims — can be checked without standing up a UI.
///
/// The path is a shallow circular arc **climbing from lower-left to upper-right**,
/// which is how the app icons draw the trail. An earlier version wrapped the
/// prints around a full gauge arc instead; on screen that read as an Activity
/// ring made of dashes, which is the one thing this design exists not to be.
nonisolated struct TrailGeometry: Equatable, Sendable {

    /// Where the trail begins and ends, in unit coordinates of the frame.
    ///
    /// Both are held off the edges, because the goal marker is drawn *around*
    /// the end point and would otherwise be clipped by the frame.
    var start = CGPoint(x: 0.11, y: 0.80)
    var end = CGPoint(x: 0.84, y: 0.26)

    /// How far the path bows away from the straight line between them, as a
    /// fraction of that line's length. Positive bows up and to the left, the
    /// way the icon's trail curves.
    var bow: Double = 0.09

    /// How many prints make up a full goal, and therefore how coarsely the day
    /// is resolved. Kept low on purpose: a footprint has to be big enough to
    /// read *as a footprint*, and two dozen of them turn into a dotted line.
    /// Precision lives in the step count next to the trail, not in the trail.
    var printCount: Int = 7

    /// How far left and right prints sit either side of the path, as a fraction
    /// of a print's length.
    ///
    /// **Constant by design, and this is load-bearing.** In clinical footprint
    /// plots lateral offset means step width (base of support). Driving it from
    /// data would assert something about the user's stance that none of Apple's
    /// mobility metrics measure — and walking asymmetry in particular is a
    /// *temporal* quantity, so putting it in a spatial channel that already
    /// means something else would be wrong twice over.
    var lateralOffset: Double = 0.26

    /// A print's length as a fraction of the spacing between consecutive prints.
    var printLengthRatio: Double = 0.80

    /// A print's width as a fraction of its length.
    ///
    /// Taken from the glyph rather than chosen, because squashing the print to
    /// a different ratio than the icon drew it is the fastest way to stop it
    /// looking like a foot.
    var printAspect: Double = FootprintShape.naturalAspect
}

/// One placed footprint.
nonisolated struct FootprintPlacement: Equatable, Identifiable, Sendable {

    nonisolated enum Side: Hashable, Sendable {
        case left
        case right
    }

    let id: Int
    /// Centre of the print, in the frame's coordinate space.
    let position: CGPoint
    /// Rotation in radians. At 0 the toe points right.
    let angle: Double
    let side: Side
    /// How much of this print has been earned: 0 not at all, 1 fully. Only the
    /// leading print is ever partial, which is what makes the trail advance
    /// smoothly rather than a whole print at a time.
    let completion: Double
}

/// The circular arc the prints walk along, resolved for a particular frame.
nonisolated struct TrailTrack: Equatable, Sendable {
    let center: CGPoint
    let radius: Double
    /// Angle of the trail's first point, in radians.
    let start: Double
    /// Signed sweep from `start` to the trail's last point. Negative means the
    /// walk runs anticlockwise in screen coordinates.
    let delta: Double

    var end: Double { start + delta }

    func point(at t: Double) -> CGPoint {
        let theta = start + t * delta
        return CGPoint(x: center.x + cos(theta) * radius,
                       y: center.y + sin(theta) * radius)
    }

    /// Direction of travel at `t`, in radians. Leads the radius by a quarter
    /// turn, flipped when the walk runs the other way round the circle.
    func heading(at t: Double) -> Double {
        start + t * delta + (delta >= 0 ? .pi / 2 : -.pi / 2)
    }

    var length: Double { abs(delta) * radius }
}

nonisolated struct FootprintTrailLayout: Equatable, Sendable {

    var geometry: TrailGeometry

    init(geometry: TrailGeometry = TrailGeometry()) {
        self.geometry = geometry
    }

    // MARK: - The track

    /// Resolves the two endpoints and the bow into a circle.
    ///
    /// The centre sits on the far side of the chord from the bulge, at the
    /// distance that makes the arc pass through both endpoints with the
    /// requested sagitta.
    func track(in size: CGSize) -> TrailTrack {
        let a = CGPoint(x: geometry.start.x * size.width, y: geometry.start.y * size.height)
        let b = CGPoint(x: geometry.end.x * size.width, y: geometry.end.y * size.height)

        let chord = hypot(b.x - a.x, b.y - a.y)
        guard chord > 0 else {
            return TrailTrack(center: a, radius: 0, start: 0, delta: 0)
        }

        // A straight trail is a circle of infinite radius, which the maths below
        // cannot express, so a floor keeps it merely very flat.
        let sagitta = max(chord * abs(geometry.bow), 0.001)
        let radius = (chord * chord / 4 + sagitta * sagitta) / (2 * sagitta)

        let direction = CGPoint(x: (b.x - a.x) / chord, y: (b.y - a.y) / chord)
        // Rotate the direction a quarter turn. With y growing downward this
        // points to the walker's right, which is the side the centre goes when
        // the bow is positive.
        let normal = CGPoint(x: -direction.y, y: direction.x)
        let sign: Double = geometry.bow >= 0 ? 1 : -1
        let toCenter = (radius * radius - chord * chord / 4).squareRoot()

        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        let center = CGPoint(x: mid.x + normal.x * toCenter * sign,
                             y: mid.y + normal.y * toCenter * sign)

        let startAngle = atan2(a.y - center.y, a.x - center.x)
        let endAngle = atan2(b.y - center.y, b.x - center.x)

        // Take the short way round, so the trail never doubles back across the
        // frame when the endpoints happen to straddle the -pi/+pi seam.
        var delta = endAngle - startAngle
        while delta > .pi { delta -= 2 * .pi }
        while delta < -.pi { delta += 2 * .pi }

        return TrailTrack(center: center, radius: radius, start: startAngle, delta: delta)
    }

    // MARK: - Derived measurements

    /// Spacing between consecutive print centres, measured along the arc.
    func spacing(in size: CGSize) -> Double {
        guard geometry.printCount > 0 else { return 0 }
        return track(in: size).length / Double(geometry.printCount)
    }

    func printSize(in size: CGSize) -> CGSize {
        let length = spacing(in: size) * geometry.printLengthRatio
        return CGSize(width: length, height: length * geometry.printAspect)
    }

    /// The smallest a print may get before it stops reading as a shoe print and
    /// starts reading as a smudge.
    private static let minimumPrintLength: Double = 9

    /// A copy of this layout with the print count reduced until each print is
    /// large enough to recognise.
    ///
    /// This is what lets one component serve a 400pt hero and a 40pt
    /// complication: at small sizes the trail keeps its shape and simply
    /// resolves the day more coarsely, rather than dissolving into a dotted
    /// line.
    func fitted(to size: CGSize) -> FootprintTrailLayout {
        guard geometry.printCount > 0 else { return self }
        let usable = track(in: size).length * geometry.printLengthRatio
        let maximumCount = Int(usable / Self.minimumPrintLength)
        guard maximumCount < geometry.printCount else { return self }

        var reduced = geometry
        reduced.printCount = max(3, maximumCount)
        return FootprintTrailLayout(geometry: reduced)
    }

    // MARK: - Placement

    /// - Parameter progress: fraction of the goal walked. Values above 1 are
    ///   clamped, so walking past the goal fills the trail and stops rather
    ///   than starting a confusing second lap.
    func placements(progress: Double, in size: CGSize) -> [FootprintPlacement] {
        let count = geometry.printCount
        guard count > 0, size.width > 0, size.height > 0 else { return [] }

        let track = track(in: size)
        let length = printSize(in: size).width
        let earned = min(max(progress, 0), 1) * Double(count)
        let handedness: Double = track.delta >= 0 ? 1 : -1

        return (0..<count).map { index in
            // Half a step in, so the first and last prints sit inside the trail
            // rather than straddling its ends.
            let t = (Double(index) + 0.5) / Double(count)
            let side: FootprintPlacement.Side = index.isMultiple(of: 2) ? .left : .right

            // Offset is perpendicular to travel, which is the same relationship
            // a real pair of feet has to the line of progression.
            let heading = track.heading(at: t)
            let offset = (side == .left ? -1.0 : 1.0) * handedness * geometry.lateralOffset * length
            let base = track.point(at: t)

            return FootprintPlacement(
                id: index,
                position: CGPoint(x: base.x + cos(heading + .pi / 2) * offset,
                                  y: base.y + sin(heading + .pi / 2) * offset),
                angle: heading,
                side: side,
                completion: min(max(earned - Double(index), 0), 1)
            )
        }
    }
}
