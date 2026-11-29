import CadenceFeatures
import Foundation

/// Single source of truth for Cladiron's shared layout rhythm. Kept in
/// CadenceFeatures (Foundation only) so "these controls are the same height" and
/// "these surfaces share Home's spacing" are unit-tested facts, not visual
/// claims. The app maps these `Double`s to `CGFloat` at the call site.
///
/// Field test 2026-08-18 issue 3: Quick Start / Custom Workout / Suggest a Workout /
/// Start Workout each carried their own hard-coded height (52/56/60/64) and font.
public enum LayoutMetrics {
    // MARK: Full-width actions

    /// Height of every primary full-width action button (Home Start Workout,
    /// Quick Start, Custom Workout, Suggest a Workout, plan-editor Start Workout,
    /// and the Home Suggest a Workout action).
    public static let actionButtonHeight: Double = 56
    /// Corner radius of a full-width action button.
    public static let actionButtonCornerRadius: Double = 16
    /// Vertical gap between two stacked full-width actions. Deliberately the SAME
    /// value as `sectionSpacing`: field test 2026-08-19 #5 called out that two
    /// stacked Home actions sat closer together than the gap between the second
    /// action and the next card, which read as a layout bug. One page rhythm,
    /// everywhere — buttons and bounding boxes alike.
    public static let actionButtonSpacing: Double = sectionSpacing

    // MARK: Page rhythm (Home is the reference)

    /// Gap between top-level sections on a scrolling surface.
    public static let sectionSpacing: Double = 20
    /// Outer page padding.
    public static let pagePadding: Double = 16
    /// Inner horizontal/vertical padding for the Today section cards (This Week,
    /// Start a Workout). Field test doubled the previous 8-pt inset.
    public static let sectionCardPadding: Double = pagePadding
    /// Workout Plan exercise-row padding. Tighter than a regular card because
    /// the plan is a dense ordered list.
    public static let planRowPadding: Double = 10
    /// Gap between Workout Plan exercise rows.
    public static let planRowSpacing: Double = 8
    /// Gap between the set-entry sections and the bottom Log action. Matches the
    /// visible 18-pt rhythm between Weight and Reps after the footer's own
    /// 10-pt top bar padding.
    public static let setEditorFooterGap: Double = 8
    /// Gap between rows inside a card.
    public static let cardRowSpacing: Double = 12
    /// Gap between a card's heading and its first row.
    public static let cardHeadingSpacing: Double = 10
    /// Inner padding of a card.
    public static let cardPadding: Double = 16
    /// Corner radius of every bounded card. One value so a card on the live
    /// workout screen is the same shape as a card on Home (field test
    /// 2026-08-19 #5).
    public static let cardCornerRadius: Double = 16
}
