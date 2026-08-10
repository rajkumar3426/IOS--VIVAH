import SwiftUI

/// Sizes a sheet to its content, the way Android's ModalBottomSheet does.
///
/// iOS has no wrap-content detent — `.large` always fills the screen and
/// `.medium` always takes half of it — so the content measures itself and feeds
/// its height back as a custom detent. `.large` stays in the set so a form that
/// really is taller than the screen, or one grown by a large Dynamic Type
/// setting, can still be dragged up rather than scrolled inside a short sheet.

/// Height the sheet content wants.
struct SheetContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// The sheet's own bottom safe-area inset (the home indicator strip). It is not
/// part of the measured content but it is part of the detent, so leaving it out
/// opens every sheet a home indicator too short and clips its last row.
private struct SheetBottomInsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    /// Reports this view's height as the height its sheet should open to.
    ///
    /// Put it on the content *inside* a ScrollView — a ScrollView always accepts
    /// whatever height it is offered, so measuring that reports the full screen
    /// and the sheet never shrinks.
    func measuringSheetContentHeight() -> some View {
        background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: SheetContentHeightKey.self,
                    value: geo.size.height
                )
            }
        )
    }

    /// Opens the sheet at the height its content measured, on an opaque ground.
    /// Pair with `measuringSheetContentHeight()` on the content itself.
    func fittedSheet() -> some View {
        modifier(FittedSheet())
    }
}

private struct FittedSheet: ViewModifier {
    @State private var contentHeight: CGFloat = 0
    @State private var bottomInset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            // Emitted below both readers on purpose: a preference only travels
            // up the tree, so measuring above them would leave the inset at 0
            // and the sheet permanently a home indicator too short.
            .background(
                GeometryReader { geo in
                    Color.clear.preference(
                        key: SheetBottomInsetKey.self,
                        value: geo.safeAreaInsets.bottom
                    )
                }
            )
            .onPreferenceChange(SheetContentHeightKey.self) { contentHeight = $0 }
            .onPreferenceChange(SheetBottomInsetKey.self) { bottomInset = $0 }
            // A sheet with no opaque background of its own shows the screen
            // behind it through the system material. White rather than
            // systemBackground: every label inside these sheets is a fixed dark
            // brand colour, so the ground under them has to stay light in either
            // appearance. Android sets containerColor = White for the same reason.
            .presentationBackground(Color.white)
            // Before the first layout pass there is nothing to measure, so the
            // sheet opens large and settles — never the other way round, which
            // would show a sliver of a sheet and grow it.
            .presentationDetents(
                contentHeight > 0
                    ? [.height(contentHeight + bottomInset), .large]
                    : [.large]
            )
    }
}
