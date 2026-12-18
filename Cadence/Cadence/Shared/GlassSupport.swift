import SwiftUI
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Master switch for custom Liquid Glass call sites. iOS 17-25 always use the
/// material fallback regardless of this flag.
enum GlassFeature {
    static let isEnabled = true
}

extension View {
    /// Liquid Glass on iOS 26+, the call site's existing material on iOS 17-25
    /// or when the feature flag is disabled.
    @ViewBuilder
    func cadenceGlass<S: Shape>(
        in shape: S = Capsule(),
        tint: Color? = nil,
        interactive: Bool = false,
        fallback: Material = .ultraThinMaterial
    ) -> some View {
        if GlassFeature.isEnabled, #available(iOS 26.0, *) {
            glassEffect(GlassFactory.regular(tint: tint, interactive: interactive), in: shape)
        } else {
            background(fallback, in: shape)
        }
    }

    /// Content surfaces stay content surfaces. Liquid Glass belongs on controls
    /// floating over them; applying it to every card made the hierarchy noisy
    /// and stacked glass harder to read in both appearances.
    @ViewBuilder
    func cadenceGlassCard<S: Shape>(
        in shape: S = RoundedRectangle(cornerRadius: 16, style: .continuous),
        tint: Color? = nil,
        interactive: Bool = false,
        fallback: Material = .thinMaterial
    ) -> some View {
        background(.background.secondary, in: shape)
    }

    /// Liquid Glass on iOS 26+, otherwise the call site's original non-material
    /// background style. Use this for existing solid/gradient entry controls.
    @ViewBuilder
    func cadenceGlassBackground<S: Shape>(
        in shape: S,
        tint: Color? = nil,
        interactive: Bool = false,
        fallback: AnyShapeStyle
    ) -> some View {
        if GlassFeature.isEnabled, #available(iOS 26.0, *) {
            glassEffect(GlassFactory.regular(tint: tint, interactive: interactive), in: shape)
        } else {
            background(fallback, in: shape)
        }
    }

    /// Toolbar controls sit inside the system's own Liquid Glass container on
    /// iOS 26. Adding a second `glassEffect` there draws a visible ring inside
    /// the toolbar's ring, so only the pre-26 fallback gets a background.
    @ViewBuilder
    func cadenceToolbarGlassFallback<S: Shape>(
        in shape: S = Capsule(),
        fallback: Material = .ultraThinMaterial
    ) -> some View {
        if #available(iOS 26.0, *) {
            self
        } else {
            background(fallback, in: shape)
        }
    }

    /// Adds glass only when the SDK/runtime supports it; older OSes render the
    /// view exactly as provided by the caller.
    @ViewBuilder
    func cadenceGlassIfAvailable<S: Shape>(
        in shape: S,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        if GlassFeature.isEnabled, #available(iOS 26.0, *) {
            glassEffect(GlassFactory.regular(tint: tint, interactive: interactive), in: shape)
        } else {
            self
        }
    }

    /// Glass button on iOS 26+, matching bordered button style elsewhere.
    @ViewBuilder
    func cadenceGlassButton(prominent: Bool = false, tint: Color? = nil,
                            compact: Bool = false) -> some View {
        if GlassFeature.isEnabled, #available(iOS 26.0, *) {
            glassButtonStyled(prominent: prominent, tint: tint, compact: compact)
        } else {
            borderedButtonStyled(prominent: prominent, tint: tint, compact: compact)
        }
    }

    @ViewBuilder
    func glassGroup(spacing: CGFloat = 12) -> some View {
        if GlassFeature.isEnabled, #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { self }
        } else {
            self
        }
    }

    /// Keeps a system menu presentation out of any inherited animation
    /// transaction. A parent spring animation can otherwise re-transaction the
    /// menu content and make it flash open/closed during dashboard updates.
    func cadenceStableMenu() -> some View {
        self.transaction { $0.animation = nil }
    }

    @available(iOS 26.0, *)
    @ViewBuilder
    private func glassButtonStyled(prominent: Bool, tint: Color?, compact: Bool) -> some View {
        if prominent {
            buttonStyle(.glassProminent)
                .controlSize(compact ? .small : .large)
                .tint(tint)
        } else {
            buttonStyle(.glass)
                .controlSize(compact ? .small : .large)
                .tint(tint)
        }
    }

    @ViewBuilder
    private func borderedButtonStyled(prominent: Bool, tint: Color?, compact: Bool) -> some View {
        if prominent {
            buttonStyle(.borderedProminent)
                .controlSize(compact ? .small : .large)
                .tint(tint)
        } else {
            buttonStyle(.bordered)
                .controlSize(compact ? .small : .large)
                .tint(tint)
        }
    }
}

struct CadenceGlassBackdrop: View {
    var tint: Color = CadenceTheme.accent

    var body: some View {
        ZStack {
            CadenceTheme.groupedSurface
            tint.opacity(0.04)
        }
        .ignoresSafeArea()
    }
}

@available(iOS 26.0, *)
private enum GlassFactory {
    static func regular(tint: Color?, interactive: Bool) -> Glass {
        var glass: Glass = .regular
        if let tint { glass = glass.tint(tint) }
        if interactive { glass = glass.interactive() }
        return glass
    }
}

/// The shape every bounded card is filled/clipped with. Pairs with
/// `cadenceGlassCard()` so a card on the live workout screen is the same shape,
/// padding and material as a card on Home (field test 2026-08-19 #5).
enum CadenceCardShape {
    static var rounded: RoundedRectangle {
        RoundedRectangle(cornerRadius: CGFloat(LayoutMetrics.cardCornerRadius), style: .continuous)
    }
}
