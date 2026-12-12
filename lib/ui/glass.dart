import 'dart:ui';

import 'package:flutter/material.dart';

class BubbleBackground extends StatelessWidget {
  const BubbleBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD9E7FF), Color(0xFFF8D7F0), Color(0xFFD9FBE8)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned(top: -40, left: -30, child: _Orb(color: Color(0xFFFFC2D4), size: 220)),
          const Positioned(top: 180, right: -50, child: _Orb(color: Color(0xFFC5B6FF), size: 180)),
          const Positioned(bottom: 40, left: -20, child: _Orb(color: Color(0xFFB8F2D4), size: 200)),
          SafeArea(child: child),
        ],
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.85), shape: BoxShape.circle),
      ),
    );
  }
}

class GlassPanel extends StatelessWidget {
  const GlassPanel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.radius = 32});

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.46),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.8), width: 1.2),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class BlobFace extends StatelessWidget {
  const BlobFace({super.key, required this.mood});

  final String mood;

  @override
  Widget build(BuildContext context) {
    final palette = switch (mood) {
      'home' => const [Color(0xFFFFB3C7), Color(0xFFFFD0A8)],
      'quiet' => const [Color(0xFFD4C2FF), Color(0xFFF3C6FF)],
      'out' => const [Color(0xFFA9D4FF), Color(0xFFC8F0FF)],
      'learning' => const [Color(0xFFB8F2D0), Color(0xFFD7F7A8)],
      'paused' => const [Color(0xFFE4E0EA), Color(0xFFF7F1F4)],
      'usual' => const [Color(0xFFFFD6A8), Color(0xFFFFC2D4)],
      _ => const [Color(0xFFFFC2D4), Color(0xFFD7C4F7)],
    };
    final smile = mood == 'quiet' || mood == 'paused';
    return Container(
      width: 210,
      height: 210,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: palette),
        border: Border.all(color: Colors.white.withValues(alpha: 0.8), width: 3),
        boxShadow: [
          BoxShadow(color: palette.first.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 12)),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned(left: 52, top: 78, child: _Eye()),
          const Positioned(right: 52, top: 78, child: _Eye()),
          Positioned(
            bottom: 62,
            child: Container(
              width: smile ? 28 : 42,
              height: smile ? 8 : 18,
              decoration: BoxDecoration(
                color: const Color(0xFF2B2440).withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Eye extends StatelessWidget {
  const _Eye();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Container(
        width: 12,
        height: 12,
        decoration: const BoxDecoration(color: Color(0xFF2B2440), shape: BoxShape.circle),
      ),
    );
  }
}
