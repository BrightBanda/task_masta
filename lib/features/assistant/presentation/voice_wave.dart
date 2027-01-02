import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Maps the recogniser's loudness (Android reports roughly -2 to 10 dB) to 0–1.
double normaliseSoundLevel(double level) =>
    ((level + 2) / 12).clamp(0.0, 1.0).toDouble();

/// Bars that move with the microphone level, and lie flat in silence.
class VoiceWave extends StatefulWidget {
  const VoiceWave({super.key, required this.level, required this.color});

  /// Current loudness, 0–1.
  final ValueListenable<double> level;
  final Color color;

  @override
  State<VoiceWave> createState() => _VoiceWaveState();
}

class _VoiceWaveState extends State<VoiceWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// Follows [VoiceWave.level] smoothly, since readings arrive in jumps.
  double _shown = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(
      () => _shown += (widget.level.value - _shown) * 0.2,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: Listenable.merge([_controller, widget.level]),
      builder: (context, _) => CustomPaint(
        size: const Size(double.infinity, 32),
        painter: _WavePainter(
          // With reduced motion the bars only change height with the voice.
          level: _controller.isAnimating ? _shown : widget.level.value,
          phase: _controller.value * 2 * math.pi,
          color: widget.color,
        ),
      ),
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter({required this.level, required this.phase, required this.color});

  final double level;
  final double phase;
  final Color color;

  static const _barWidth = 3.0;
  static const _step = 6.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = _barWidth
      ..strokeCap = StrokeCap.round;
    final count = (size.width / _step).floor();
    for (var i = 0; i < count; i++) {
      // Tallest in the middle, tapering to the ends.
      final taper = math.sin(math.pi * (i + 0.5) / count);
      final ripple = 0.55 + 0.45 * math.sin(i * 0.7 - phase);
      final half = 0.5 + (size.height - _barWidth) / 2 * level * taper * ripple;
      final x = (i + 0.5) * _step;
      canvas.drawLine(
        Offset(x, size.height / 2 - half),
        Offset(x, size.height / 2 + half),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.level != level || old.phase != phase || old.color != color;
}
