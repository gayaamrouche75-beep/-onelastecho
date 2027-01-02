import 'dart:math';

import 'package:flutter/material.dart';

import 'social.dart' show ActivityTracker;

const _mascotAccent = Color(0xFFB7FF63);
const _mascotSurface = Color(0xFF07110C);

/// Petite mascotte animée dessinée en Flutter (aucun fichier externe requis).
///
/// Pour la remplacer un jour par une vraie mascotte 3D : exporte depuis ton
/// logiciel 3D une courte vidéo en boucle (mp4, quelques secondes), ajoute
/// le fichier dans `assets/mascot.mp4`, déclare-le dans `pubspec.yaml` sous
/// `flutter: assets:`, ajoute la dépendance `video_player`, puis remplace
/// `const MascotWidget()` par un widget utilisant VideoPlayerController.asset
/// (voir README pour le code prêt à coller).
class MascotWidget extends StatefulWidget {
  const MascotWidget({super.key, this.size = 72});
  final double size;

  @override
  State<MascotWidget> createState() => _MascotWidgetState();
}

class _MascotWidgetState extends State<MascotWidget> with TickerProviderStateMixin {
  late final AnimationController _breath;
  late final AnimationController _blink;
  String? _bubble;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
      ..repeat(reverse: true);
    _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 160));
    _scheduleBlink();
  }

  void _scheduleBlink() {
    final delay = Duration(milliseconds: 2200 + Random().nextInt(2600));
    Future<void>.delayed(delay, () async {
      if (!mounted) return;
      await _blink.forward();
      if (!mounted) return;
      await _blink.reverse();
      _scheduleBlink();
    });
  }

  @override
  void dispose() {
    _breath.dispose();
    _blink.dispose();
    super.dispose();
  }

  void _greet() {
    final t = ActivityTracker.instance;
    final left = (t.goal - t.todaySteps.value).clamp(0, t.goal);
    final text = left <= 0
        ? 'Objectif du jour atteint, bravo ! 🎉'
        : 'Encore $left pas pour atteindre ton objectif 💪';
    setState(() => _bubble = text);
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _bubble = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _greet,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_bubble != null)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              constraints: const BoxConstraints(maxWidth: 180),
              decoration: BoxDecoration(
                color: _mascotSurface,
                border: Border.all(color: _mascotAccent.withValues(alpha: 0.6)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_bubble!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: Colors.white)),
            ),
          AnimatedBuilder(
            animation: Listenable.merge([_breath, _blink]),
            builder: (context, _) => CustomPaint(
              size: Size.square(widget.size),
              painter: _MascotPainter(
                breathe: _breath.value,
                blink: _blink.value,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MascotPainter extends CustomPainter {
  _MascotPainter({required this.breathe, required this.blink});
  final double breathe;
  final double blink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final center = Offset(w / 2, h / 2);
    final bodyScale = 1.0 + breathe * 0.05;

    // Corps : goutte arrondie dégradée, légère respiration.
    final bodyRect = Rect.fromCenter(center: center, width: w * bodyScale, height: h * bodyScale);
    final bodyPaint = Paint()
      ..shader = RadialGradient(
        colors: [_mascotAccent, const Color(0xFF5BE3C8)],
      ).createShader(bodyRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, Radius.circular(w * 0.45)),
      bodyPaint,
    );

    // Antenne avec une petite bille qui suit la respiration.
    final antennaBase = Offset(center.dx, bodyRect.top);
    final antennaTip = Offset(center.dx, bodyRect.top - h * 0.14 * (1 + breathe * 0.3));
    canvas.drawLine(antennaBase, antennaTip, Paint()..color = _mascotAccent..strokeWidth = 2);
    canvas.drawCircle(antennaTip, w * 0.045, Paint()..color = Colors.white);

    // Yeux : s'aplatissent pendant le clignement.
    final eyeY = center.dy - h * 0.02;
    final eyeDx = w * 0.14;
    final eyeHeight = h * 0.11 * (1 - blink * 0.92);
    for (final dx in [-eyeDx, eyeDx]) {
      final eyeRect = Rect.fromCenter(
        center: Offset(center.dx + dx, eyeY),
        width: w * 0.07,
        height: eyeHeight.clamp(0.8, h),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(eyeRect, const Radius.circular(6)),
        Paint()..color = _mascotSurface,
      );
    }

    // Sourire discret.
    final smileRect = Rect.fromCenter(center: Offset(center.dx, center.dy + h * 0.14), width: w * 0.22, height: h * 0.1);
    canvas.drawArc(smileRect, 0.15, pi - 0.3, false,
        Paint()..color = _mascotSurface..style = PaintingStyle.stroke..strokeWidth = 2.2..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _MascotPainter old) => old.breathe != breathe || old.blink != blink;
}
