import 'package:material_ui/material_ui.dart';

const brass = Color(0xffc9a96e);
const brassHighlight = Color(0xfff2d597);

Duration effectDuration(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

/// The highlight on the material stays behind ink responses and text.
class LitCard extends StatelessWidget {
  const LitCard({super.key, required this.child, this.featured = false});
  final Widget child;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Padding(
      padding: const EdgeInsets.all(4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: featured
              ? const [
                  BoxShadow(
                    color: Color(0x28c9a96e),
                    blurRadius: 19,
                    spreadRadius: -4,
                  ),
                ]
              : null,
        ),
        child: Material(
          color: const Color(0xff201f1e),
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: featured
                    ? const Color(0xff89744e)
                    : const Color(0xff3d3933),
              ),
              gradient: RadialGradient(
                center: Alignment.topLeft,
                radius: 1.55,
                colors: [
                  brass.withValues(alpha: featured ? .21 : .085),
                  const Color(0x00c9a96e),
                ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A soft pool of light behind a transparent clay render.
class ObjectLight extends StatelessWidget {
  const ObjectLight({
    super.key,
    required this.child,
    this.active = true,
    this.color = brass,
  });
  final Widget child;
  final bool active;
  final Color color;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: effectDuration(context, 240),
    curve: Curves.easeOut,
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: Alignment.center,
        radius: .5,
        colors: [
          color.withValues(alpha: active ? .4 : 0),
          color.withValues(alpha: active ? .13 : 0),
          color.withValues(alpha: 0),
        ],
        stops: const [0, .55, 1],
      ),
    ),
    child: child,
  );
}

class EffectEntrance extends StatelessWidget {
  const EffectEntrance({super.key, required this.child, this.delay = 0});
  final Widget child;
  final int delay;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    const run = 360;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: run + delay),
      child: child,
      builder: (_, value, content) {
        final t = Curves.easeOutCubic.transform(
          ((value * (run + delay) - delay) / run).clamp(0, 1),
        );
        return Transform.translate(
          offset: Offset(0, 7 * (1 - t)),
          child: Opacity(opacity: .45 + .55 * t, child: content),
        );
      },
    );
  }
}

/// A single light sweep when a set write succeeds. The button remains tappable.
class SetConfirmation extends StatelessWidget {
  const SetConfirmation({
    super.key,
    required this.savedAt,
    required this.child,
  });
  final DateTime? savedAt;
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(32),
      boxShadow: const [
        BoxShadow(color: Color(0x36c9a96e), blurRadius: 17, spreadRadius: -2),
      ],
    ),
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        if (savedAt != null && !MediaQuery.disableAnimationsOf(context))
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(savedAt),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 560),
                  curve: Curves.easeOut,
                  builder: (_, value, _) => CustomPaint(painter: _Sweep(value)),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Sweep extends CustomPainter {
  const _Sweep(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final width = size.width * .28;
    final x = -width + (size.width + 2 * width) * t;
    final bounds = Rect.fromLTWH(x - width * .5, 0, width, size.height);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment(-1, -.3),
        end: Alignment(1, .3),
        colors: [Color(0x00ffffff), Color(0x70fff5d4), Color(0x00ffffff)],
      ).createShader(bounds);
    canvas.drawRect(bounds, paint);
  }

  @override
  bool shouldRepaint(_Sweep old) => old.t != t;
}
