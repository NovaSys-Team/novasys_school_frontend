import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../controllers/splash_controller.dart';
import '../widgets/novasys_brand.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  SplashController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= SplashController(GoRouter.of(context));
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
    child: Scaffold(
      backgroundColor: const Color(0xFF0D393A),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final scale = math.min(
            constraints.maxWidth / 390,
            constraints.maxHeight / 844,
          );

          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                top: -20 * scale,
                right: -100 * scale,
                child: _SplashCircle(diameter: 320 * scale),
              ),
              Positioned(
                bottom: -16 * scale,
                left: -80 * scale,
                child: _SplashCircle(diameter: 280 * scale),
              ),
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: NovaSysBrand(),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _SplashCircle extends StatelessWidget {
  const _SplashCircle({required this.diameter});

  final double diameter;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: diameter,
    child: const DecoratedBox(
      decoration: BoxDecoration(
        color: Color(0xFF0E5250),
        shape: BoxShape.circle,
      ),
    ),
  );
}
