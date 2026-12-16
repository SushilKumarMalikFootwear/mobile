import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/website_settings.dart';

/// Shows a shoe on a podium the way the website draws it.
///
/// [podium] null: the website's built-in cylinder (until a podium is set up).
/// [color] null: the podium SVG's own colours. [offset]: shoe height in % of the
/// photo (+ is lower). [shoe] is the shoe picture (Image.network or Image.asset).
class PodiumPreview extends StatelessWidget {
  final Podium? podium;
  final Color? color;
  final double offset;
  final Widget? shoe;
  final double size;

  const PodiumPreview({
    super.key,
    required this.podium,
    required this.color,
    required this.offset,
    required this.shoe,
    required this.size,
  });

  // Same numbers as the website (globals.css and ShoeOnPodium.tsx).
  static const _cssPodiumTop = 3.0;
  static const _shoeWidth = 0.72;

  @override
  Widget build(BuildContext context) {
    final top = (podium == null ? _cssPodiumTop : 0) + offset;
    return Container(
      width: size,
      height: size,
      color: Colors.white,
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(child: podium == null ? _cylinder() : _svg(podium!)),
            if (shoe != null)
              Positioned.fill(
                child: Transform.translate(
                  offset: Offset(0, size * top / 100),
                  child: Center(
                    child: FractionallySizedBox(widthFactor: _shoeWidth, child: shoe),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _svg(Podium p) => SvgPicture.network(
    p.url,
    fit: BoxFit.contain,
    alignment: Alignment.bottomCenter,
    // Multiplies the SVG by the colour, as the website does: white becomes the
    // colour, the greys become its shades.
    colorFilter: color == null ? null : ColorFilter.mode(color!, BlendMode.modulate),
    placeholderBuilder: (_) => const Center(
      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
    ),
    errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
  );

  /// The website's built-in cream cylinder.
  Widget _cylinder() {
    final w = size * 0.78, h = size * 0.31;
    return Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        width: w,
        height: h,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: h * 0.76,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFFCFC6B8), Color(0xFFE6DFD3), Color(0xFFC4BAAB)],
                    stops: [0, 0.45, 1],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: h * 0.48,
              child: const DecoratedBox(
                decoration: ShapeDecoration(
                  shape: OvalBorder(),
                  gradient: RadialGradient(
                    center: Alignment(0, -0.3),
                    colors: [Color(0xFFF5EFE6), Color(0xFFE7DFD3)],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ▲ moves the shoe up, ▼ down, by 1%, with the current height.
class HeightControl extends StatelessWidget {
  final double value;
  final void Function(double by) onMove;
  final String label;
  final VoidCallback? onReset;
  final String? resetLabel;

  const HeightControl({
    super.key,
    required this.value,
    required this.onMove,
    required this.label,
    this.onReset,
    this.resetLabel,
  });

  @override
  Widget build(BuildContext context) {
    final shown = '${value > 0 ? '+' : ''}${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)}%';
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        Text('$label $shown'),
        IconButton.outlined(
          onPressed: value <= -40 ? null : () => onMove(-1),
          icon: const Icon(Icons.keyboard_arrow_up),
          tooltip: 'Move the shoe up',
        ),
        IconButton.outlined(
          onPressed: value >= 40 ? null : () => onMove(1),
          icon: const Icon(Icons.keyboard_arrow_down),
          tooltip: 'Move the shoe down',
        ),
        if (onReset != null) TextButton(onPressed: onReset, child: Text(resetLabel ?? 'Reset')),
      ],
    );
  }
}
