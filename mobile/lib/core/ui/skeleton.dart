import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/motion.dart';

/// Loading placeholders that keep the page's shape while data arrives, so
/// the screen does not jump when it fills in. A soft light sweeps across
/// them; with reduced motion they stay still.
class Skeleton extends StatefulWidget {
  const Skeleton({required this.child, super.key});

  final Widget child;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (animationsEnabled(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final base = colors.surface2;
    final light = Color.lerp(base, colors.surface, 0.7)!;
    return Semantics(
      label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (BuildContext context, Widget? child) {
          final t = _controller.value * 3 - 1;
          return ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (Rect bounds) => LinearGradient(
              begin: Alignment(t - 1, 0),
              end: Alignment(t + 1, 0),
              colors: <Color>[base, light, base],
              stops: const <double>[0.35, 0.5, 0.65],
            ).createShader(bounds),
            child: child,
          );
        },
      ),
    );
  }
}

/// One grey block.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({
    this.width,
    this.height = 14,
    this.radius = 8,
    super.key,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.appColors.surface2,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// [count] card-shaped rows: a tile, a title line and a shorter line.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    this.count = 4,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final int count;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Skeleton(
      child: Padding(
        padding: padding,
        child: Column(
          key: const Key('skeleton-list'),
          children: <Widget>[
            for (var i = 0; i < count; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.line),
                ),
                child: Row(
                  children: <Widget>[
                    const SkeletonBlock(width: 48, height: 48, radius: 14),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          FractionallySizedBox(
                            widthFactor: i.isEven ? 0.7 : 0.55,
                            child: const SkeletonBlock(height: 16),
                          ),
                          const SizedBox(height: 8),
                          const FractionallySizedBox(
                            widthFactor: 0.4,
                            child: SkeletonBlock(height: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
