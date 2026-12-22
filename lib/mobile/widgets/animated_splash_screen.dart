import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart' hide Animation;

import '/mobile/app/navigation/bottom_navigation.dart';

class AnimatedSplashScreen extends StatefulWidget {
  const AnimatedSplashScreen({super.key});

  @override
  State<AnimatedSplashScreen> createState() => _AnimatedSplashScreenState();
}

class _AnimatedSplashScreenState extends State<AnimatedSplashScreen>
    with SingleTickerProviderStateMixin {
  static const _asset = 'assets/icons/splash_anim.riv';
  static const _staticLogo = 'assets/icons/splash_logo.png';

  /// La animación dura 1.5s + un pequeño margen
  static const _animationDuration = Duration(milliseconds: 1700);

  File? _file;
  RiveWidgetController? _controller;
  Timer? _timer;

  late final AnimationController _exitController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  bool _hidingStarted = false;
  bool _splashRemoved = false;
  bool _precached = false;

  @override
  void initState() {
    super.initState();

    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );

    final curved = CurvedAnimation(
      parent: _exitController,
      curve: Curves.easeOutCubic,
    );

    _fadeAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(curved);

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.06),
      end: Offset.zero,
    ).animate(curved);

    _exitController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _controller?.dispose();
        _file?.dispose();
        _controller = null;
        _file = null;
        setState(() => _splashRemoved = true);
      }
    });

    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;

    final binding = WidgetsBinding.instance;
    binding.deferFirstFrame();
    precacheImage(
      const AssetImage(_staticLogo),
      context,
    ).whenComplete(binding.allowFirstFrame);
  }

  Future<void> _load() async {
    try {
      final file = await File.asset(_asset, riveFactory: Factory.rive);
      if (file == null) {
        debugPrint('[Splash] File.asset devolvió null');
        _hideSplash();
        return;
      }
      final controller = RiveWidgetController(
        file,
        artboardSelector: ArtboardSelector.byName('splash_logo'),
        stateMachineSelector: StateMachineSelector.byName('State Machine 1'),
      );
      if (!mounted) {
        controller.dispose();
        file.dispose();
        return;
      }
      setState(() {
        _file = file;
        _controller = controller;
      });
      _timer = Timer(_animationDuration, _hideSplash);
    } catch (error) {
      debugPrint('[Splash] No se pudo cargar la animación: $error');
      _hideSplash();
    }
  }

  void _hideSplash() {
    if (_hidingStarted || !mounted) return;
    _hidingStarted = true;
    _exitController.forward();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _exitController.dispose();
    _controller?.dispose();
    _file?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Stack(
      children: [
        SlideTransition(
          position: _slideAnimation,
          child: const BottomNavigation(),
        ),

        if (!_splashRemoved)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: _hidingStarted,
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Scaffold(
                  backgroundColor: const Color(0xFF100D18),
                  body: Center(
                    child: SizedBox(
                      width: 288,
                      height: 288,
                      child: controller == null
                          ? Image.asset(
                              _staticLogo,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                            )
                          : RiveWidget(
                              controller: controller,
                              fit: Fit.contain,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
