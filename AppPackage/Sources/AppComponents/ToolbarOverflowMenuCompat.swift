import AppTools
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


extension View {
    /// iOS 27 的导航栏最小化行为在旧系统上的空实现。
    @ViewBuilder
    public func toolbarMinimizationBehaviorCompat(
        minimizes: Bool,
        for bar: ToolbarPlacement
    ) -> some View {
        if #available(iOS 27.0, *) {
            toolbarMinimizationBehavior(minimizes ? .automatic : .never, for: bar)
        } else {
            self
        }
    }
}

extension View {
    /// iOS 27 才有的状态栏工具栏可见性；旧系统上保持系统默认。
    @ViewBuilder
    public func toolbarVisibilityForStatusBarCompat(_ visibility: Visibility) -> some View {
        if #available(iOS 27.0, *) {
            toolbarVisibility(visibility, for: .statusBar)
        } else {
            self
        }
    }
}

/// 与 `ToolbarItem` 等价，并在 iOS 27 上追加高可见性优先级。
public struct HighPriorityToolbarItem<Content: View>: ToolbarContent {
    private let placement: ToolbarItemPlacement
    private let hidesSharedBackground: Bool
    private let content: Content

    public init(
        placement: ToolbarItemPlacement,
        hidesSharedBackground: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.placement = placement
        self.hidesSharedBackground = hidesSharedBackground
        self.content = content()
    }

    public var body: some ToolbarContent {
        if #available(iOS 27.0, *) {
            ToolbarItem(placement: placement) { content }
                .sharedBackgroundVisibility(hidesSharedBackground ? .hidden : .automatic)
                .visibilityPriority(.high)
        } else if #available(iOS 26.0, *) {
            ToolbarItem(placement: placement) { content }
                .sharedBackgroundVisibility(hidesSharedBackground ? .hidden : .automatic)
        } else {
            ToolbarItem(placement: placement) { content }
        }
    }
}
