import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BootSplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const BootSplashScreen({super.key, required this.onFinished});

  @override
  State<BootSplashScreen> createState() => _BootSplashScreenState();
}

class _BootSplashScreenState extends State<BootSplashScreen> with TickerProviderStateMixin {
  late AnimationController _entranceController;
  late AnimationController _exitController;

  late Animation<double> _logoScale;
  late Animation<double> _logoOpacity;
  
  // Slide & Reveal Animations
  late Animation<double> _spacingAnimation;
  late Animation<double> _textRevealAnimation;
  late Animation<double> _textOpacity;
  late Animation<double> _textSpacing;
  
  late Animation<double> _bgFade;

  @override
  void initState() {
    super.initState();

    // Entrance animation controller (0.0s to 2.0s)
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    // Exit transition controller (fade out the entire screen starting at 2.6s)
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    // 1. Logo entrance (scale and opacity) in the center
    _logoScale = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOutCubic),
      ),
    );

    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.4, curve: Curves.easeIn),
      ),
    );

    // 2. Slide and Reveal (Spacing expansion and Text clip-width reveal)
    _spacingAnimation = Tween<double>(begin: 0.0, end: 24.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.45, 0.75, curve: Curves.easeInOutCubic),
      ),
    );

    _textRevealAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.45, 0.75, curve: Curves.easeInOutCubic),
      ),
    );

    // 3. Text opacity and letter-spacing expanding
    _textOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.5, 0.75, curve: Curves.easeIn),
      ),
    );

    _textSpacing = Tween<double>(begin: 4.0, end: 14.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.45, 0.85, curve: Curves.easeOutExpo),
      ),
    );

    // 4. Background fade out on exit
    _bgFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _exitController,
        curve: Curves.easeOut,
      ),
    );

    // Start entrance animations
    _entranceController.forward();

    // Queue exit fade out and complete splash (aligned with snappy 1.8s audio duration)
    Future.delayed(const Duration(milliseconds: 2100), () {
      if (mounted) {
        _exitController.forward().then((_) {
          widget.onFinished();
        });
      }
    });
  }



  @override
  void dispose() {
    _entranceController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_entranceController, _exitController]),
      builder: (context, child) {
        return Opacity(
          opacity: _bgFade.value,
          child: Container(
            color: const Color(0xFF05070C), // Matching minimal scaffold background
            child: Stack(
              children: [
                // Minimal ambient center depth glow
                Positioned.fill(
                  child: Center(
                    child: Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            Colors.white.withOpacity(0.03 * _logoOpacity.value),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Centered Row that slides the logo left and reveals the text dynamically
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Minimalist Wireframe Logo Image
                      Opacity(
                        opacity: _logoOpacity.value,
                        child: Transform.scale(
                          scale: _logoScale.value,
                          child: Image.asset(
                            'assets/logos/logo.png',
                            width: 80,
                            height: 80,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),

                      // Space that animates open to slide logo to left
                      SizedBox(width: _spacingAnimation.value),

                      // Text Reveal container (expands width from 0 to full size)
                      ClipRect(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: _textRevealAnimation.value,
                          child: Opacity(
                            opacity: _textOpacity.value,
                            child: Text(
                              'NEBULA',
                              style: TextStyle(
                                fontSize: 28, // Bigger minimalist text
                                fontWeight: FontWeight.bold,
                                letterSpacing: _textSpacing.value,
                                color: const Color(0xFFF8FAFC),
                                shadows: [
                                  Shadow(
                                    color: Colors.white.withOpacity(0.1),
                                    offset: const Offset(0, 0),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
