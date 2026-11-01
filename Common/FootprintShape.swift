import SwiftUI

/// One shoe print, traced directly from the app icons.
///
/// The outline is not hand-authored. Four attempts at drawing it as bezier
/// curves produced a leaf, a bean, a wedge and a pair of eggs, and looking at
/// the icon's own geometry explains why: its prints are not anatomical feet.
/// They are two rounded pieces — a broad egg for the sole and a smaller wedge
/// for the heel — with **flat edges facing each other** across a gap. That
/// facing pair is what makes the mark read as one foot in two parts rather
/// than as two unrelated blobs, and it is exactly what free-hand curves kept
/// smoothing away.
///
/// So the points below come from the icon itself: `tools/trace_footprint.py` + `tools/emit_glyph.py`
/// masks the periwinkle in `gait-icons/iOS 1024.png`, takes the connected
/// components, pairs a sole with its heel, rotates the pair onto a horizontal
/// axis and normalises it. Regenerate rather than edit by hand if the icon ever
/// changes.
///
/// The print is drawn **toe pointing right**, filling `rect`, so a caller that
/// has already rotated into the direction of travel gets the orientation free.
/// `rect` should be about 2.60:1 — see `naturalAspect`.
nonisolated struct FootprintShape: Shape {

    var side: FootprintPlacement.Side

    /// Width divided by length, as measured off the icon. `TrailGeometry`
    /// matches its `printAspect` to this, because squashing the print to a
    /// different ratio is the fastest way to stop it looking like a foot.
    static let naturalAspect: Double = 0.3841

    func path(in rect: CGRect) -> Path {
        var path = Path()
        append(Self.solePoints, to: &path, in: rect)
        append(Self.heelPoints, to: &path, in: rect)
        return path
    }

    private func append(_ points: [(x: Double, y: Double)],
                        to path: inout Path,
                        in rect: CGRect) {
        guard let first = points.first else { return }

        // y is mirrored for the left foot, so a left and a right print read as
        // a pair rather than as the same stamp twice.
        func place(_ point: (x: Double, y: Double)) -> CGPoint {
            let y = side == .right ? point.y : 1 - point.y
            return CGPoint(x: rect.minX + point.x * rect.width,
                           y: rect.minY + y * rect.height)
        }

        path.move(to: place(first))
        for point in points.dropFirst() {
            path.addLine(to: place(point))
        }
        path.closeSubpath()
    }

    private static let solePoints: [(x: Double, y: Double)] = [
        (0.5417, 0.0391), (0.5602, 0.0284), (0.5772, 0.0203), (0.5943, 0.0137),
        (0.6115, 0.0083), (0.6280, 0.0040), (0.6436, 0.0022), (0.6587, 0.0028),
        (0.6728, 0.0046), (0.6857, 0.0074), (0.6983, 0.0102), (0.7111, 0.0125),
        (0.7236, 0.0157), (0.7356, 0.0201), (0.7477, 0.0252), (0.7604, 0.0319),
        (0.7739, 0.0403), (0.7875, 0.0492), (0.8006, 0.0576), (0.8132, 0.0670),
        (0.8254, 0.0775), (0.8370, 0.0881), (0.8476, 0.0988), (0.8588, 0.1122),
        (0.8721, 0.1291), (0.8866, 0.1475), (0.9006, 0.1666), (0.9137, 0.1882),
        (0.9267, 0.2125), (0.9397, 0.2391), (0.9520, 0.2685), (0.9635, 0.3011),
        (0.9745, 0.3376), (0.9842, 0.3769), (0.9914, 0.4153), (0.9959, 0.4541),
        (0.9983, 0.4946), (0.9988, 0.5327), (0.9969, 0.5695), (0.9923, 0.6093),
        (0.9851, 0.6498), (0.9765, 0.6882), (0.9666, 0.7244), (0.9547, 0.7581),
        (0.9412, 0.7886), (0.9275, 0.8148), (0.9139, 0.8372), (0.9002, 0.8576),
        (0.8862, 0.8773), (0.8719, 0.8956), (0.8575, 0.9115), (0.8435, 0.9254),
        (0.8303, 0.9373), (0.8179, 0.9469), (0.8060, 0.9548), (0.7940, 0.9623),
        (0.7816, 0.9695), (0.7696, 0.9756), (0.7577, 0.9804), (0.7440, 0.9847),
        (0.7294, 0.9883), (0.7163, 0.9917), (0.7042, 0.9954), (0.6920, 0.9980),
        (0.6791, 0.9983), (0.6650, 0.9973), (0.6498, 0.9956), (0.6340, 0.9928),
        (0.6186, 0.9884), (0.6029, 0.9821), (0.5858, 0.9737), (0.5673, 0.9635),
        (0.5486, 0.9514), (0.5301, 0.9370), (0.5136, 0.9204), (0.5024, 0.8998),
        (0.4976, 0.8699), (0.4962, 0.8288), (0.4954, 0.7812), (0.4944, 0.7308),
        (0.4929, 0.6794), (0.4912, 0.6334), (0.4900, 0.5950), (0.4891, 0.5531),
        (0.4883, 0.5032), (0.4874, 0.4540), (0.4867, 0.4094), (0.4859, 0.3656),
        (0.4851, 0.3194), (0.4843, 0.2710), (0.4835, 0.2210), (0.4826, 0.1711),
        (0.4830, 0.1279), (0.4886, 0.0968), (0.5021, 0.0737), (0.5214, 0.0541)
    ]

    private static let heelPoints: [(x: Double, y: Double)] = [
        (0.0401, 0.2750), (0.0479, 0.2625), (0.0555, 0.2532), (0.0629, 0.2458),
        (0.0710, 0.2387), (0.0796, 0.2319), (0.0874, 0.2268), (0.0944, 0.2236),
        (0.1019, 0.2209), (0.1099, 0.2176), (0.1175, 0.2152), (0.1250, 0.2139),
        (0.1333, 0.2130), (0.1422, 0.2120), (0.1504, 0.2110), (0.1581, 0.2101),
        (0.1664, 0.2092), (0.1755, 0.2081), (0.1850, 0.2070), (0.1943, 0.2063),
        (0.2035, 0.2068), (0.2136, 0.2079), (0.2251, 0.2089), (0.2357, 0.2127),
        (0.2421, 0.2243), (0.2445, 0.2448), (0.2453, 0.2717), (0.2459, 0.3013),
        (0.2470, 0.3296), (0.2483, 0.3541), (0.2493, 0.3756), (0.2498, 0.3967),
        (0.2501, 0.4175), (0.2505, 0.4375), (0.2508, 0.4590), (0.2512, 0.4828),
        (0.2516, 0.5066), (0.2520, 0.5282), (0.2523, 0.5482), (0.2527, 0.5697),
        (0.2531, 0.5935), (0.2535, 0.6181), (0.2541, 0.6431), (0.2552, 0.6692),
        (0.2565, 0.6967), (0.2576, 0.7266), (0.2581, 0.7582), (0.2571, 0.7845),
        (0.2520, 0.7989), (0.2419, 0.8036), (0.2293, 0.8039), (0.2173, 0.8025),
        (0.2064, 0.8007), (0.1958, 0.7993), (0.1859, 0.7985), (0.1769, 0.7976),
        (0.1684, 0.7959), (0.1601, 0.7938), (0.1518, 0.7916), (0.1437, 0.7895),
        (0.1363, 0.7873), (0.1290, 0.7846), (0.1220, 0.7812), (0.1162, 0.7777),
        (0.1105, 0.7745), (0.1033, 0.7707), (0.0957, 0.7658), (0.0891, 0.7604),
        (0.0826, 0.7546), (0.0754, 0.7477), (0.0683, 0.7397), (0.0617, 0.7304),
        (0.0545, 0.7193), (0.0469, 0.7071), (0.0396, 0.6948), (0.0330, 0.6814),
        (0.0273, 0.6655), (0.0221, 0.6480), (0.0172, 0.6296), (0.0129, 0.6105),
        (0.0094, 0.5913), (0.0068, 0.5731), (0.0047, 0.5556), (0.0030, 0.5362),
        (0.0016, 0.5128), (0.0007, 0.4871), (0.0007, 0.4613), (0.0014, 0.4378),
        (0.0025, 0.4168), (0.0045, 0.3950), (0.0073, 0.3724), (0.0107, 0.3523),
        (0.0147, 0.3345), (0.0197, 0.3178), (0.0258, 0.3028), (0.0327, 0.2889)
    ]
}

#Preview("Footprint glyph") {
    ZStack {
        SkyBackgroundView()
        VStack(spacing: 28) {
            ForEach([FootprintPlacement.Side.left, .right], id: \.self) { side in
                HStack(spacing: 28) {
                    FootprintShape(side: side)
                        .fill(BrandPalette.mark)
                    FootprintShape(side: side)
                        .stroke(BrandPalette.mark, lineWidth: 2)
                }
                .frame(width: 320, height: 320 * FootprintShape.naturalAspect)
            }
        }
    }
}
