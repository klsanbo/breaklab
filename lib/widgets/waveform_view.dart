import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/waveform_data.dart';

enum MarkerKind { tip, rack }

/// Paints a WAV waveform with playback cursor and draggable manual markers.
class WaveformView extends StatelessWidget {
  const WaveformView({
    super.key,
    required this.waveform,
    required this.width,
    required this.height,
    this.cursorSampleIndex,
    this.tipSampleIndex,
    this.rackSampleIndex,
    this.selectedMarker,
    this.onSelectSample,
    this.onDragSample,
  });

  final WaveformData waveform;
  final double width;
  final double height;
  final int? cursorSampleIndex;
  final int? tipSampleIndex;
  final int? rackSampleIndex;
  final MarkerKind? selectedMarker;
  final ValueChanged<int>? onSelectSample;
  final ValueChanged<int>? onDragSample;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: onSelectSample == null
          ? null
          : (details) => onSelectSample!(_sampleAt(details.localPosition.dx)),
      onPanStart: onSelectSample == null
          ? null
          : (details) => onSelectSample!(_sampleAt(details.localPosition.dx)),
      onPanUpdate: onSelectSample == null && onDragSample == null
          ? null
          : (details) {
              final sample = _sampleAt(details.localPosition.dx);
              (onDragSample ?? onSelectSample)?.call(sample);
            },
      child: CustomPaint(
        size: Size(width, height),
        painter: _WaveformPainter(
          waveform: waveform,
          colorScheme: Theme.of(context).colorScheme,
          labelStyle: Theme.of(context).textTheme.labelSmall,
          cursorSampleIndex: cursorSampleIndex,
          tipSampleIndex: tipSampleIndex,
          rackSampleIndex: rackSampleIndex,
          selectedMarker: selectedMarker,
        ),
      ),
    );
  }

  int _sampleAt(double dx) {
    if (waveform.frameCount <= 1 || width <= 0) {
      return 0;
    }
    final fraction = (dx / width).clamp(0.0, 1.0);
    return (fraction * (waveform.frameCount - 1)).round();
  }
}

class _WaveformPainter extends CustomPainter {
  const _WaveformPainter({
    required this.waveform,
    required this.colorScheme,
    required this.labelStyle,
    this.cursorSampleIndex,
    this.tipSampleIndex,
    this.rackSampleIndex,
    this.selectedMarker,
  });

  final WaveformData waveform;
  final ColorScheme colorScheme;
  final TextStyle? labelStyle;
  final int? cursorSampleIndex;
  final int? tipSampleIndex;
  final int? rackSampleIndex;
  final MarkerKind? selectedMarker;

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()..color = colorScheme.surfaceContainerHighest;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)),
      background,
    );

    final centerY = size.height / 2;
    canvas.drawLine(
      Offset(0, centerY),
      Offset(size.width, centerY),
      Paint()
        ..color = colorScheme.outlineVariant
        ..strokeWidth = 1,
    );

    final peaks = waveform.peaks;
    if (peaks.isNotEmpty) {
      final strokeWidth = math.max(1.0, size.width / peaks.length * 0.58);
      final wavePaint = Paint()
        ..color = colorScheme.primary
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      final usableHeight = size.height - 32;
      final xScale = size.width / peaks.length;
      for (var index = 0; index < peaks.length; index++) {
        final x = index * xScale;
        final halfHeight = math.max(1, peaks[index] * usableHeight / 2);
        canvas.drawLine(
          Offset(x, centerY - halfHeight),
          Offset(x, centerY + halfHeight),
          wavePaint,
        );
      }
    }

    _drawMarker(
      canvas,
      size,
      sampleIndex: tipSampleIndex,
      label: 'TIP',
      color: Colors.lightBlue.shade700,
      selected: selectedMarker == MarkerKind.tip,
    );
    _drawMarker(
      canvas,
      size,
      sampleIndex: rackSampleIndex,
      label: 'RACK',
      color: Colors.deepOrange.shade700,
      selected: selectedMarker == MarkerKind.rack,
    );

    final cursor = cursorSampleIndex;
    if (cursor != null) {
      final x = _xForSample(cursor, size.width);
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = Colors.green.shade700
          ..strokeWidth = 2,
      );
    }
  }

  void _drawMarker(
    Canvas canvas,
    Size size, {
    required int? sampleIndex,
    required String label,
    required Color color,
    required bool selected,
  }) {
    if (sampleIndex == null) {
      return;
    }
    final x = _xForSample(sampleIndex, size.width);
    final paint = Paint()
      ..color = color
      ..strokeWidth = selected ? 4 : 2;
    canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    canvas.drawCircle(Offset(x, 15), selected ? 7 : 5, paint);

    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: (labelStyle ?? const TextStyle()).copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final labelX = (x + 6)
        .clamp(2.0, math.max(2.0, size.width - textPainter.width - 2))
        .toDouble();
    textPainter.paint(canvas, Offset(labelX, 3));
  }

  double _xForSample(int sampleIndex, double width) {
    if (waveform.frameCount <= 1) {
      return 0;
    }
    final clamped = sampleIndex.clamp(0, waveform.frameCount - 1);
    return clamped / (waveform.frameCount - 1) * width;
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) {
    return oldDelegate.waveform != waveform ||
        oldDelegate.cursorSampleIndex != cursorSampleIndex ||
        oldDelegate.tipSampleIndex != tipSampleIndex ||
        oldDelegate.rackSampleIndex != rackSampleIndex ||
        oldDelegate.selectedMarker != selectedMarker ||
        oldDelegate.colorScheme != colorScheme;
  }
}
