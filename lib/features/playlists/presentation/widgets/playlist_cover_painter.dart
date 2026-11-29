import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A repeatable, procedural offline cover.
///
/// Generates a concert stage lighting visual (background gradient, overhead
/// radial glow, angled light beams, and sinusoidal wave ribbons) deterministically
/// based on the playlist [name].
class PlaylistCoverPainter extends CustomPainter {
  const PlaylistCoverPainter(this.name);

  final String name;

  // --- Virtual Canvas Geometry ---
  static const double _virtualWidth = 360.0;
  static const double _virtualHeight = 178.0;
  static const Rect _stage = Rect.fromLTWH(0, 0, _virtualWidth, _virtualHeight);

  // --- Hash & Deterministic Seed Constants ---
  static const int _hashInitialSeed = 17;
  static const int _hashMultiplier = 31;
  static const int _hashBitmask = 0xffff;
  static const double _hashMaxSeed = 65535.0;

  // --- Stage Lighting Palette (Concert Violet & Indigo) ---
  static const List<Color> _backgroundColors = [
    Color(0xFF2A1456),
    Color(0xFF261643),
    Color(0xFF120D24),
  ];

  static const List<Color> _overheadGlowColors = [
    Color(0xFF834AE4),
    Color(0x88703FCB),
    Color(0x004A299E),
  ];

  static const List<Color> _beamColors = [
    Color(0x445D60FF),
    Color(0x00503997),
  ];

  static const List<double> _beamOrigins = [205.0, 239.0, 273.0];
  static const double _beamTopY = -4.0;

  // --- Sinusoidal Wave Ribbons ---
  static const int _ribbonCount = 74;
  static const double _ribbonStrokeWidth = 1.05;
  static const int _ribbonXMin = -4;
  static const int _ribbonXMax = 364;
  static const int _ribbonXStep = 3;
  static const List<double> _ribbonColorStops = [0.0, 0.34, 0.62, 1.0];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // 1. Calculate deterministic seed and phase angle from the playlist name.
    final seed = name.runes.fold<int>(
      _hashInitialSeed,
      (hash, n) => (hash * _hashMultiplier + n) & _hashBitmask,
    );
    final phase = seed / _hashMaxSeed * math.pi * 2;
    final bounds = Offset.zero & size;

    // 2. Draw base stage background gradient.
    final ground = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: _backgroundColors,
      ).createShader(bounds);

    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawRect(bounds, ground);

    // 3. Normalize coordinates to the virtual stage grid (360x178).
    canvas.scale(size.width / _virtualWidth, size.height / _virtualHeight);

    // 4. Draw overhead radial lights glow.
    final lights = Paint()
      ..shader = RadialGradient(
        center: Alignment(0.48 + 0.25 * math.cos(phase), -0.96),
        radius: 1.25,
        colors: _overheadGlowColors,
      ).createShader(_stage);
    canvas.drawRect(_stage, lights);

    // 5. Draw angled spotlight beams fanning out from the stage ceiling.
    for (final origin in _beamOrigins) {
      final beam = Path()
        ..moveTo(origin, _beamTopY)
        ..lineTo(origin - 55 - phase * 5, _virtualHeight)
        ..lineTo(origin - 127 - phase * 5, _virtualHeight)
        ..close();
      final beamPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _beamColors,
        ).createShader(_stage);
      canvas.drawPath(beam, beamPaint);
    }

    // 6. Draw 74 flowing wave ribbons with variable harmonic frequencies.
    final highlightHue = 248.0 + seed % 45;
    final ribbonGradientColors = [
      const Color(0xFF8A67FF),
      const Color(0xFFE6CDFF),
      HSLColor.fromAHSL(1, highlightHue, 0.95, 0.72).toColor(),
      const Color(0xFF6354DB),
    ];

    final light = Paint()
      ..shader = LinearGradient(
        colors: ribbonGradientColors,
        stops: _ribbonColorStops,
      ).createShader(_stage)
      ..style = PaintingStyle.stroke
      ..strokeWidth = _ribbonStrokeWidth;

    for (var line = 0; line < _ribbonCount; line++) {
      final t = line / (_ribbonCount - 1);
      final path = Path();
      for (var x = _ribbonXMin; x <= _ribbonXMax; x += _ribbonXStep) {
        final u = x / _virtualWidth;
        final envelope = math.sin(u * 3.3 + t * 1.5 + phase * 0.15);
        final y =
            38 +
            t * 95 -
            40 * math.sin(u * 6.1 + t * 3.4 + phase) * envelope -
            29 * math.cos(u * 8.4 - t * 2.6 + phase * 0.7) +
            (u - 0.5) * 28;
        if (x == _ribbonXMin) {
          path.moveTo(x.toDouble(), y);
        } else {
          path.lineTo(x.toDouble(), y);
        }
      }
      canvas.drawPath(path, light);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(PlaylistCoverPainter oldDelegate) =>
      name != oldDelegate.name;
}
