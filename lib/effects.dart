import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';

/// Filtres appliqués à l'affichage (non destructifs : la photo envoyée à
/// Cloudinary reste intacte, seul l'affichage dans l'application change).
const List<String> photoFilterKeys = ['none', 'lumiere', 'flou', 'grain'];

String photoFilterLabel(String key) {
  switch (key) {
    case 'lumiere':
      return 'Lumière';
    case 'flou':
      return 'Flou artistique';
    case 'grain':
      return 'Grain';
    default:
      return 'Aucun';
  }
}

/// Enrobe [child] (typiquement une image) avec le filtre désigné par [filter].
class PhotoFilter extends StatelessWidget {
  const PhotoFilter({super.key, required this.filter, required this.child});
  final String? filter;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    switch (filter) {
      case 'lumiere':
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            1.12, 0, 0, 0, 14,
            0, 1.08, 0, 0, 10,
            0, 0, 1.0, 0, 4,
            0, 0, 0, 1, 0,
          ]),
          child: child,
        );
      case 'flou':
        return Stack(
          fit: StackFit.passthrough,
          children: [
            child,
            Positioned.fill(
              child: Opacity(
                opacity: 0.55,
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: ColorFiltered(
                    colorFilter: const ColorFilter.mode(Colors.white10, BlendMode.screen),
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        );
      case 'grain':
        return Stack(
          fit: StackFit.passthrough,
          children: [
            child,
            const Positioned.fill(child: _GrainOverlay()),
          ],
        );
      default:
        return child;
    }
  }
}

class _GrainOverlay extends StatelessWidget {
  const _GrainOverlay();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Opacity(
        opacity: 0.12,
        child: CustomPaint(painter: _GrainPainter()),
      ),
    );
  }
}

class _GrainPainter extends CustomPainter {
  // Graine fixe : le grain ne scintille pas à chaque reconstruction du widget.
  static final Random _rng = Random(42);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final count = (size.width * size.height / 14).clamp(80, 2200).round();
    for (var i = 0; i < count; i++) {
      final x = _rng.nextDouble() * size.width;
      final y = _rng.nextDouble() * size.height;
      final shade = _rng.nextBool() ? Colors.white : Colors.black;
      paint.color = shade;
      canvas.drawRect(Rect.fromLTWH(x, y, 1.1, 1.1), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GrainPainter old) => false;
}

/// Rangée de vignettes pour choisir un filtre, avec aperçu miniature.
class FilterPicker extends StatelessWidget {
  const FilterPicker({
    super.key,
    required this.preview,
    required this.selected,
    required this.onSelected,
  });
  final Widget preview;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        children: [
          for (final key in photoFilterKeys)
            GestureDetector(
              onTap: () => onSelected(key),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected == key ? const Color(0xFFB7FF63) : Colors.white24,
                          width: selected == key ? 2 : 1,
                        ),
                      ),
                      child: PhotoFilter(filter: key, child: preview),
                    ),
                    const SizedBox(height: 4),
                    Text(photoFilterLabel(key), style: const TextStyle(fontSize: 10)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
