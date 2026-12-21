import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart';

import '/mobile/app/navigation/bottom_navigation.dart';

class AnimatedSplashScreen extends StatefulWidget {
  const AnimatedSplashScreen({super.key});

  @override
  State<AnimatedSplashScreen> createState() => _AnimatedSplashScreenState();
}

class _AnimatedSplashScreenState extends State<AnimatedSplashScreen> {
  static const _asset = 'assets/icons/splash_anim.riv';
  static const _animationName = 'Timeline 1';

  static const _animationDuration = Duration(milliseconds: 2000);

  File? _file;
  Artboard? _artboard;
  SingleAnimationPainter? _painter;
  Timer? _timer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final file = await File.asset(_asset, riveFactory: Factory.rive);
      final artboard = file?.defaultArtboard();
      if (file == null || artboard == null) {
        _goToHome();
        return;
      }
      if (!mounted) {
        artboard.dispose();
        file.dispose();
        return;
      }
      setState(() {
        _file = file;
        _artboard = artboard;
        _painter = SingleAnimationPainter(_animationName);
      });
      _timer = Timer(_animationDuration, _goToHome);
    } catch (error) {
      debugPrint('[Splash] No se pudo cargar la animación: $error');
      _goToHome();
    }
  }

  void _goToHome() {
    if (_navigated || !mounted) return;
    _navigated = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 550),
        pageBuilder: (context, animation, secondaryAnimation) =>
            const BottomNavigation(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.0, 0.06),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _painter?.dispose();
    _artboard?.dispose();
    _file?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final artboard = _artboard;
    final painter = _painter;
    return Scaffold(
      backgroundColor: const Color(0xFF100D18),
      body: Center(
        child: SizedBox(
          width: 320,
          height: 320,
          child: artboard == null || painter == null
              ? const SizedBox.shrink()
              : RiveArtboardWidget(artboard: artboard, painter: painter),
        ),
      ),
    );
  }
}
