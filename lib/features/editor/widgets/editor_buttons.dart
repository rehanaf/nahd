import 'package:flutter/material.dart';
import 'package:smooth_corner/smooth_corner.dart';

import '../../../core/theme/app_theme.dart';

/// A circular toolbar button (used in the top capsule and sidebars).
class EditorIconButton extends StatelessWidget {
  final IconData icon;
  final bool active;
  final Color? color;
  final bool disabled;
  final VoidCallback? onTap;
  final double size;

  const EditorIconButton({
    super.key,
    required this.icon,
    this.active = false,
    this.color,
    this.disabled = false,
    this.onTap,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).appColors;
    final Color bg = active
        ? (color ?? const Color(0xFF2563EB))
        : Colors.transparent;
    final Color iconColor = active
        ? Colors.white
        : disabled
        ? palette.border
        : palette.textSecondary;
    return InkWell(
      onTap: disabled ? null : onTap,
      borderRadius: BorderRadius.circular(10),
      child: SmoothContainer(
        width: 40,
        height: 40,
        smoothness: 1.0,
        color: bg,
        borderRadius: BorderRadius.circular(10),
        child: Center(
          child: Icon(icon, size: size, color: iconColor),
        ),
      ),
    );
  }
}

/// A tappable color circle button for color pickers in the sidebar.
/// Same 40x40 hit area as [EditorIconButton]; renders a filled circle using
/// the given [color] at 32x32 inside it.
class ColorCircle extends StatelessWidget {
  final Color color;
  final bool disabled;
  final VoidCallback? onTap;

  const ColorCircle({
    super.key,
    required this.color,
    this.disabled = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).appColors;
    return InkWell(
      onTap: disabled ? null : onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: disabled ? palette.border : color,
            shape: BoxShape.circle,
            border: Border.all(
              color: palette.textSecondary.withValues(alpha: 0.4),
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }
}

/// A solid (opaque) overlay capsule (used for the top bar and floating
/// tool bars). The background is fully opaque — no translucency — so the
/// canvas never shows through the tools.
class OverlayCapsule extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;

  const OverlayCapsule({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(4),
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).appColors;
    return SmoothContainer(
      padding: padding,
      smoothness: 1.0,
      // Solid/pekat background: fully opaque, never see-through.
      color: palette.background,
      borderRadius: borderRadius,
      side: BorderSide(color: palette.border),
      child: child,
    );
  }
}

/// A normal docked panel: flush with the screen edge, square corners,
/// solid background, and a single border on the inner edge — not a floating
/// rounded capsule. [borderRight] draws the divider on the right side (left
/// sidebar) or left side (right sidebar). Background colour matches
/// [OverlayCapsule] (`palette.background`) so side tools and capsules
/// share one solid colour.
class SideToolPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool borderRight;

  const SideToolPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(4),
    this.borderRight = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).appColors;
    final divider = BorderSide(color: palette.border);
    // The Material ancestor matters: ListTile/InkWell inside the panel
    // paint their hover/splash ink on the nearest Material. Without it
    // they bind to the far-away route Material and the splash is hidden
    // behind this panel's opaque background (this is why the Drawer
    // menu list shows hover effects — Drawer supplies its own Material —
    // while the plain-Container side panel did not). Same solid colour
    // as OverlayCapsule.
    return Material(
      color: palette.background,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          border: Border(
            left: borderRight ? BorderSide.none : divider,
            right: borderRight ? divider : BorderSide.none,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Where the sub-tool capsule appears relative to the main capsule.
enum ToolGroupPlacement { right, bottom }

/// One selectable sub-tool of a [ToolGroupButton].
class ToolGroupSub {
  final IconData icon;
  final Color? color;
  final String key;

  const ToolGroupSub({required this.icon, required this.key, this.color});
}

/// A tool button that is part of the tool mode: the main button is a plain
/// [EditorIconButton] like the rest of the capsule, and tapping it activates
/// the tool (switching the active mode). Tapping it again while active opens a
/// floating dropdown sub-tool capsule over the overlay, so the parent capsule's
/// style/layout stays unchanged. [placement] decides where the dropdown opens:
/// `bottom` (centred below the main button, top bar) or `right` (beside it,
/// aligned top-to-bottom, sidebar).
class ToolGroupButton extends StatefulWidget {
  final List<ToolGroupSub> subTools;
  final String selectedKey;
  final ValueChanged<String> onSelect;
  final ToolGroupPlacement placement;

  /// Whether the group's tool is currently the active tool/mode.
  final bool active;

  /// Called when the main button is tapped while the tool is not active.
  final VoidCallback onActivate;

  const ToolGroupButton({
    super.key,
    required this.subTools,
    required this.selectedKey,
    required this.onSelect,
    required this.active,
    required this.onActivate,
    this.placement = ToolGroupPlacement.bottom,
  });

  @override
  State<ToolGroupButton> createState() => _ToolGroupButtonState();
}

class _ToolGroupButtonState extends State<ToolGroupButton> {
  OverlayEntry? _entry;
  final LayerLink _layerLink = LayerLink();

  ToolGroupSub get _selected => widget.subTools.firstWhere(
    (s) => s.key == widget.selectedKey,
    orElse: () => widget.subTools.first,
  );

  @override
  void dispose() {
    _remove();
    super.dispose();
  }

  void _remove() {
    _entry?.remove();
    _entry = null;
  }

  void _close() {
    if (_entry != null) _remove();
  }

  void _handleMainTap() {
    if (!widget.active) {
      widget.onActivate();
    }
    if (_entry != null) {
      _close();
    } else {
      _open();
    }
  }

  void _open() {
    final overlayState = Overlay.of(context);
    _entry = OverlayEntry(
      builder: (ctx) {
        return Stack(
          children: [
            // Barrier to catch taps outside and close the dropdown.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  if (_entry != null) _close();
                },
              ),
            ),
            Positioned(
              child: CompositedTransformFollower(
                link: _layerLink,
                showWhenUnlinked: false,
                targetAnchor: widget.placement == ToolGroupPlacement.bottom
                    ? Alignment.bottomCenter
                    : Alignment.topRight,
                followerAnchor: widget.placement == ToolGroupPlacement.bottom
                    ? Alignment.topCenter
                    : Alignment.topLeft,
                offset: widget.placement == ToolGroupPlacement.bottom
                    ? const Offset(0, 8)
                    : const Offset(8, 0),
                child: Material(
                  type: MaterialType.transparency,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap:
                        () {}, // Blocks taps from reaching the background barrier
                    child: _subBar(),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    overlayState.insert(_entry!);
  }

  Widget _subBar() {
    final subs = <Widget>[];
    for (int i = 0; i < widget.subTools.length; i++) {
      final s = widget.subTools[i];
      if (i > 0) {
        subs.add(
          widget.placement == ToolGroupPlacement.bottom
              ? const SizedBox(width: 4)
              : const SizedBox(height: 4),
        );
      }
      subs.add(
        EditorIconButton(
          icon: s.icon,
          active: s.key == widget.selectedKey,
          color: s.color,
          onTap: () {
            print(
              "Dropdown item tapped: key=${s.key}, selectedKey=${widget.selectedKey}",
            );
            widget.onSelect(s.key);
            _close();
          },
        ),
      );
    }
    return OverlayCapsule(
      padding: const EdgeInsets.all(4),
      child: widget.placement == ToolGroupPlacement.bottom
          ? Row(mainAxisSize: MainAxisSize.min, children: subs)
          : Column(mainAxisSize: MainAxisSize.min, children: subs),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keep state in sync: if the tool becomes inactive while the dropdown is
    // open, close it.
    if (!widget.active && _entry != null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.active) _close();
      });
    }
    return CompositedTransformTarget(
      link: _layerLink,
      child: EditorIconButton(
        icon: _selected.icon,
        active: widget.active,
        color: _selected.color,
        onTap: _handleMainTap,
      ),
    );
  }
}

/// Rounded panel container used by drawers and modals.
class EditorPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const EditorPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).appColors;
    return SmoothContainer(
      padding: padding,
      smoothness: 1.0,
      color: palette.backgroundElement,
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: palette.border),
      child: child,
    );
  }
}
