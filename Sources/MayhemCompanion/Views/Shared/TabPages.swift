import SwiftUI

/// A part of the app with tabs on top and one page at a time below, turned the way the skin turns its pages.
struct TabPages<Tab: Hashable, Filters: View, Extra: View, Page: View>: View {
    /// The part of the app these pages belong to, so that their sheets arrive in order.
    let scope: String
    let tabs: [Tab]
    @Binding var tab: Tab
    let title: (Tab) -> String
    /// Changes with every page, also when something opens inside the same tab.
    let key: String
    @ViewBuilder let filters: () -> Filters
    /// Stands at the end of the row of tabs.
    @ViewBuilder let extra: () -> Extra
    @ViewBuilder let page: () -> Page

    var body: some View {
        let _ = EntranceClock.show(key, in: scope)
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    strip
                    filters()
                    Spacer(minLength: 8)
                    extra()
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        strip
                        Spacer(minLength: 0)
                        extra()
                    }
                    HStack(spacing: 12) { filters() }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .skinStrip()
            ZStack {
                page().frame(maxWidth: .infinity, maxHeight: .infinity).id(key).transition(AppTheme.skin.turn)
            }
            .animation(AppTheme.skin.turnTiming, value: key)
            .clipShape(Rectangle())
        }
        .skinGround()
    }

    private var strip: some View { SkinTabs(tabs, selection: $tab, padding: 11, folds: true) { title($0) } }
}
