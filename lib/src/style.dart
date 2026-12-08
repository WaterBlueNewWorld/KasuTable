import 'package:material_ui/material_ui.dart';

/// How a [KasuTable] looks. Every colour left null comes from the
/// surrounding [ColorScheme], so light, dark and custom schemes work
/// without configuration.
@immutable
class KasuTableStyle {
  /// Creates a style.
  const KasuTableStyle({
    this.ruleColor,
    this.hoverColor,
    this.headerColor,
    this.sortIconColor,
    this.resizeHandleColor,
    this.cellPadding = const EdgeInsets.symmetric(horizontal: 16),
  });

  /// The horizontal rules under the header and every row. Default: the
  /// scheme's `outlineVariant`.
  final Color? ruleColor;

  /// A row's background while the mouse is over it. Default: the scheme's
  /// `onSurface` at 4 %.
  final Color? hoverColor;

  /// The header row's background. Default: none (the table's own).
  final Color? headerColor;

  /// The sort arrow. Default: the scheme's `onSurfaceVariant`.
  final Color? sortIconColor;

  /// A resizable column's edge in the header while it is hovered, focused or
  /// dragged (otherwise it is drawn in [ruleColor]). Default: the scheme's
  /// `primary`.
  final Color? resizeHandleColor;

  /// Space around every header and cell.
  final EdgeInsetsGeometry cellPadding;

  /// This style with the scheme's defaults filled in.
  KasuTableStyle resolve(ColorScheme scheme) => KasuTableStyle(
    ruleColor: ruleColor ?? scheme.outlineVariant,
    hoverColor: hoverColor ?? scheme.onSurface.withValues(alpha: 0.04),
    headerColor: headerColor,
    sortIconColor: sortIconColor ?? scheme.onSurfaceVariant,
    resizeHandleColor: resizeHandleColor ?? scheme.primary,
    cellPadding: cellPadding,
  );
}
