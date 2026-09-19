import SwiftUI

/// A whole number that counts through the values in between when animated.
///
/// `.contentTransition(.numericText())` rolls the digits once however far the
/// number moved, so 0 to 7,412 reads as a single flick. This interpolates the
/// value itself, which lets the numeral keep pace with the trail filling
/// beside it. Pair it with a monospaced-digit font or the width jitters.
struct CountingText: View, Animatable {

    var value: Double

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(Int(value.rounded()), format: .number)
    }
}
