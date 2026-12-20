import AppTools
public import SwiftUI

// iOS 26 引入的 Liquid Glass 界面在 26 及以上保持原样；iOS 18–25 上退回系统材质与常规控件，
// 也就是“旧系统用旧系统的样子”。所有入口都集中在这个文件里，调用点只改名字。

// MARK: - Scroll edge

/// `ScrollEdgeEffectStyle` 在 iOS 26 才有；旧系统上不做处理，导航栏回落到默认外观。
public enum ScrollEdgeStyleCompat {
    case automatic
    case soft
    case hard
}

extension View {
    @ViewBuilder
    public func scrollEdgeEffectStyleCompat(_ style: ScrollEdgeStyleCompat, for edges: Edge.Set) -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectStyle(style.systemStyle, for: edges)
        } else {
            self
        }
    }

    @ViewBuilder
    public func scrollEdgeEffectHiddenCompat(_ hidden: Bool = true, for edges: Edge.Set) -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectHidden(hidden, for: edges)
        } else {
            self
        }
    }
}

@available(iOS 26.0, *)
extension ScrollEdgeStyleCompat {
    var systemStyle: ScrollEdgeEffectStyle {
        switch self {
        case .automatic: .automatic
        case .soft: .soft
        case .hard: .hard
        }
    }
}

// MARK: - Safe area bar

extension View {
    /// `safeAreaBar` 在 iOS 26 才有；旧系统用 `safeAreaInset` 表达同样的布局意图。
    @ViewBuilder
    public func safeAreaBarCompat<Content: View>(
        edge: VerticalEdge,
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: edge, alignment: alignment, spacing: spacing, content: content)
        } else {
            safeAreaInset(edge: edge, alignment: alignment, spacing: spacing, content: content)
        }
    }
}

// MARK: - Glass

/// 玻璃的常用形态。旧系统统一映射到 `Material`。
public enum GlassCompatStyle {
    case regular
    case interactive
    case clear
    case clearInteractive
    case tinted(Color)
    case tintedInteractive(Color)
}

extension View {
    /// 玻璃背景，形状缺省为胶囊。旧系统上是 `.regularMaterial`。
    @ViewBuilder
    public func glassEffectCompat(_ style: GlassCompatStyle = .regular) -> some View {
        glassEffectCompat(style, in: Capsule())
    }

    @ViewBuilder
    public func glassEffectCompat(_ style: GlassCompatStyle = .regular, in shape: some Shape) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(style.systemGlass, in: shape)
        } else {
            background(legacyFill(style), in: shape)
        }
    }
}

/// `GlassEffectContainer` 在旧系统上只是透传内容。
public struct GlassEffectContainerCompat<Content: View>: View {
    private let content: Content

    public init(spacing: CGFloat = 0, @ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
    }
}

@available(iOS 26.0, *)
extension GlassCompatStyle {
    var systemGlass: Glass {
        switch self {
        case .regular: .regular
        case .interactive: .regular.interactive()
        case .clear: .clear
        case .clearInteractive: .clear.interactive()
        case .tinted(let color): .regular.tint(color)
        case .tintedInteractive(let color): .regular.tint(color).interactive()
        }
    }
}

private func legacyFill(_ style: GlassCompatStyle) -> AnyShapeStyle {
    AnyShapeStyle(.regularMaterial)
}

// MARK: - Glass button styles

extension View {
    /// `.buttonStyle(.glass)` / `.glassProminent` 在旧系统上退回常规按钮样式。
    @ViewBuilder
    public func glassButtonStyleCompat(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if prominent {
                buttonStyle(.glassProminent)
            } else {
                buttonStyle(.glass)
            }
        } else if prominent {
            buttonStyle(.borderedProminent)
        } else {
            buttonStyle(.bordered)
        }
    }
}

// MARK: - Toolbar spacer

/// `ToolbarSpacer` 在 iOS 26 才有；旧系统用弹性占位代替。
public struct ToolbarSpacerCompat: ToolbarContent {
    public enum Sizing {
        case flexible
        case fixed(CGFloat)
    }

    private let sizing: Sizing

    public init(_ sizing: Sizing = .flexible) {
        self.sizing = sizing
    }

    public var body: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarSpacer(.flexible, placement: .bottomBar)
        } else {
            ToolbarItem(placement: .bottomBar) {
                switch sizing {
                case .flexible:
                    Spacer(minLength: 0)
                case .fixed(let width):
                    Spacer(minLength: 0).frame(width: width)
                }
            }
        }
    }
}


extension View {
    /// `navigationSubtitle` 在 iOS 26 才有；旧系统上不显示副标题。
    @ViewBuilder
    public func navigationSubtitleCompat(_ subtitle: String) -> some View {
        if #available(iOS 26.0, *) {
            navigationSubtitle(subtitle)
        } else {
            self
        }
    }
}
