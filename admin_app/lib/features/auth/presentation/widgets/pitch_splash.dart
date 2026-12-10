import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

// The launch moment: a pitch drawn on around a mark that never moves.
//
// The OS layer (the Android 12 splash window, the iOS launch storyboard) shows the brand
// ink field with the mark at 104 dp, dead centre, and nothing else. The first Flutter frame
// is that exact composition, so the handover between the two is invisible, and the pitch
// then draws on around the mark.
//
// Every distance in this file is in logical pixels, which are dp on Android and points on
// iOS. That is what makes the Flutter frame land on the same pixels the system drew. Do not
// swap them for ScreenUtil .w/.h values: those scale with the device and the mark would
// change size at the handover, which is the exact defect this replaces.

/// Size of the brand tile, in dp/pt. Must match TILE_DP in scripts/generate_launch_assets.py.
const double kSplashMarkSize = 104;

/// Distance from the screen centre down to the wordmark's centre.
const double kSplashWordmarkOffset = 92;

/// Distance from the screen centre down to the tagline's centre.
const double kSplashSubtitleOffset = 124;

/// The whole draw-on, in milliseconds.
const int kSplashDrawMs = 1800;

/// The windows below are written in milliseconds of a 900ms reference sequence and
/// converted to fractions of the whole, so [kSplashDrawMs] sets the pace on its own and no
/// window has to be retuned when it changes.
const double _referenceDrawMs = 900;

double _at(double milliseconds) => milliseconds / _referenceDrawMs;

double _segment(double progress, double start, double end) {
  if (progress <= start) return 0;
  if (progress >= end) return 1;
  return Curves.easeOutCubic.transform((progress - start) / (end - start));
}

/// The static part of the sequence plus the drawn-on pitch, for one progress value.
class PitchSplashFrame extends StatelessWidget {
  const PitchSplashFrame({
    super.key,
    required this.progress,
    required this.subtitle,
    this.pulse = 1,
  });

  /// 0 at the handover, 1 when the sequence has finished.
  final double progress;

  /// The player app shows the tagline, the admin app shows "Admin".
  final String subtitle;

  /// 1 at rest. The caller breathes it down and back up while it waits on a slow auth
  /// check, so the settled frame is the approved composition and only a slow start moves.
  final double pulse;

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final wordmark = _segment(progress, _at(560), _at(820));
    final subtitleIn = _segment(progress, _at(700), _at(880));

    return ColoredBox(
      color: AppColors.brandInk,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(painter: PitchPainter(progress: progress, pulse: pulse)),
          ),
          Center(
            child: Image.asset(
              'assets/brand/icon.png',
              width: kSplashMarkSize,
              height: kSplashMarkSize,
              semanticLabel: 'Marmah 90',
            ),
          ),
          Center(
            child: Transform.translate(
              offset: Offset(0, kSplashWordmarkOffset + 12 * (1 - wordmark)),
              child: Opacity(
                opacity: wordmark,
                child: Image.asset(
                  'assets/brand/wordmark-${isArabic ? 'arabic' : 'latin'}.png',
                  height: isArabic ? 34 : 26,
                ),
              ),
            ),
          ),
          Center(
            child: Transform.translate(
              offset: const Offset(0, kSplashSubtitleOffset),
              child: Opacity(
                opacity: subtitleIn,
                child: Text(
                  subtitle,
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.brandMuted),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws the pitch. One painter, one number: every element has its own window inside
/// [kSplashDrawMs], so the whole sequence is tuned from this file alone.
class PitchPainter extends CustomPainter {
  const PitchPainter({required this.progress, this.pulse = 1});

  final double progress;

  /// Scales the lime circle's opacity, so a slow auth check reads as breathing rather than
  /// frozen. The circle is the only lime on screen.
  final double pulse;

  static const Color _chalk = AppColors.pitchChalk;
  static const Color _lime = AppColors.pitchLime;
  static const double _margin = 18;
  static const double _lineWidth = 1.3;
  static const double _circleRadius = 152;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final centre = Offset(w / 2, h / 2);

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = _lineWidth
      ..color = _chalk;

    // Every straight marking grows outward from its own centre line, both ways at once.
    // A box drawn from one corner leaves half-finished corners on screen for a third of a
    // second, which reads as a rendering fault; drawn from the middle it is symmetric at
    // every frame and reads as a marking opening up.

    // Touchlines.
    final touchlines = _segment(progress, _at(60), _at(380));
    if (touchlines > 0) {
      _drawOpeningRect(
        canvas,
        line,
        Rect.fromLTRB(_margin, _margin, w - _margin, h - _margin),
        touchlines,
      );
    }

    // Halfway line, out to both touchlines.
    final halfway = _segment(progress, _at(90), _at(300));
    if (halfway > 0) {
      final reach = (w - 2 * _margin) / 2 * halfway;
      canvas.drawLine(
        Offset(centre.dx - reach, centre.dy),
        Offset(centre.dx + reach, centre.dy),
        line,
      );
    }

    // Penalty area and goal area at both ends, together.
    final boxes = _segment(progress, _at(150), _at(460));
    if (boxes > 0) {
      for (final rect in _endBoxes(size)) {
        _drawOpeningRect(canvas, line, rect, boxes);
      }
    }

    if (boxes >= 1) {
      final spot = Paint()..color = _chalk;
      final goalAreaDepth = _endBoxes(size).last.height;
      for (final y in <double>[
        _margin + goalAreaDepth + 34,
        h - _margin - goalAreaDepth - 34,
      ]) {
        canvas.drawCircle(Offset(centre.dx, y), 2.4, spot);
      }
    }

    // Centre circle, in lime, clockwise from the top.
    final circle = _segment(progress, _at(260), _at(640));
    if (circle > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: _circleRadius),
        -math.pi / 2,
        2 * math.pi * circle,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = _lime.withValues(alpha: _lime.a * pulse),
      );
    }
  }

  /// The four boxes at the two ends: penalty area then goal area, top then bottom.
  List<Rect> _endBoxes(Size size) {
    final w = size.width;
    final h = size.height;
    const penaltyWidth = 200.0;
    const penaltyDepth = 100.0;
    const goalWidth = 98.0;
    const goalDepth = 42.0;
    final penaltyLeft = (w - penaltyWidth) / 2;
    final goalLeft = (w - goalWidth) / 2;
    return <Rect>[
      Rect.fromLTWH(penaltyLeft, _margin, penaltyWidth, penaltyDepth),
      Rect.fromLTWH(penaltyLeft, h - _margin - penaltyDepth, penaltyWidth, penaltyDepth),
      Rect.fromLTWH(goalLeft, _margin, goalWidth, goalDepth),
      Rect.fromLTWH(goalLeft, h - _margin - goalDepth, goalWidth, goalDepth),
    ];
  }

  /// A rectangle whose perimeter grows from the middle of its top edge, clockwise and
  /// counter-clockwise at the same rate, so it is left-right symmetric at every frame.
  void _drawOpeningRect(Canvas canvas, Paint paint, Rect rect, double fraction) {
    final top = Offset(rect.center.dx, rect.top);
    final clockwise = <Offset>[
      top,
      rect.topRight,
      rect.bottomRight,
      rect.bottomLeft,
      rect.topLeft,
      top,
    ];
    final anticlockwise = clockwise.reversed.toList();
    final reach = (rect.width + rect.height) * fraction;
    canvas.drawPath(_partialPolyline(clockwise, reach), paint);
    canvas.drawPath(_partialPolyline(anticlockwise, reach), paint);
  }

  /// The first [length] logical pixels of a polyline.
  Path _partialPolyline(List<Offset> points, double length) {
    final out = Path()..moveTo(points.first.dx, points.first.dy);
    var left = length;
    for (var i = 1; i < points.length && left > 0; i++) {
      final from = points[i - 1];
      final to = points[i];
      final span = (to - from).distance;
      if (span <= left) {
        out.lineTo(to.dx, to.dy);
        left -= span;
      } else {
        final t = left / span;
        out.lineTo(from.dx + (to.dx - from.dx) * t, from.dy + (to.dy - from.dy) * t);
        left = 0;
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(PitchPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.pulse != pulse;
}
