public import SwiftUI

/// Toolbar overflow menu that also builds and runs before iOS 27.
///
/// The system `ToolbarOverflowMenu` is iOS 27 only and draws the overflow as the navigation bar's
/// own menu. On iOS 26 the same actions are presented through a trailing `Menu`, so call sites keep
/// the single trailing-closure shape they already use.
public struct ToolbarOverflowMenuCompat<Content: View>: ToolbarContent {
    private let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some ToolbarContent {
        if #available(iOS 27.0, *) {
            ToolbarOverflowMenu { content() }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Menu { content() } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
    }
}
