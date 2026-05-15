import 'dart:math';
import 'package:flutter/material.dart';

void main() => runApp(const LiquidSwipeApp());

class LiquidSwipeApp extends StatelessWidget {
  const LiquidSwipeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Liquid Swipe Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const LiquidSwipePage(),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// SCREEN DATA
// ─────────────────────────────────────────────────────────────
const screens = [
  _ScreenData(
    gradient: [Color(0xFF0A0A2E), Color(0xFF1A1060)],
    emoji: '🌙',
    title: 'Dark Mode',
    subtitle: 'Designed for night owls.\nEasy on the eyes, all the time.',
  ),
  _ScreenData(
    gradient: [Color(0xFF0D2B1E), Color(0xFF0D4535)],
    emoji: '🌿',
    title: 'Stay Fresh',
    subtitle: 'Breathe new life into\nyour daily routine.',
  ),
  _ScreenData(
    gradient: [Color(0xFF2B0D1E), Color(0xFF4A1535)],
    emoji: '🔥',
    title: 'Go Premium',
    subtitle: 'Unlock every feature.\nNo limits. No ads.',
  ),
];

class _ScreenData {
  final List<Color> gradient;
  final String emoji, title, subtitle;

  const _ScreenData({
    required this.gradient,
    required this.emoji,
    required this.title,
    required this.subtitle,
  });
}

// ─────────────────────────────────────────────────────────────
// MAIN PAGE — holds all the state
// ─────────────────────────────────────────────────────────────
class LiquidSwipePage extends StatefulWidget {
  const LiquidSwipePage({super.key});

  @override
  State<LiquidSwipePage> createState() => _LiquidSwipePageState();
}

class _LiquidSwipePageState extends State<LiquidSwipePage>
    with TickerProviderStateMixin {
  int _currentIndex = 0;

  // dragProgress: 0.0 = idle, +1.0 = fully showing next, -1.0 = fully showing prev
  double _dragProgress = 0.0;

  // track the *intended target* (not snapFrom) so the commit is always correct
  double _snapTarget = 0.0;

  late AnimationController _snapCtrl;
  late Animation<double> _snapAnim;

  @override
  void initState() {
    super.initState();
    _snapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _snapCtrl.addListener(() {
      setState(() => _dragProgress = _snapAnim.value);
    });

    _snapCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        //  commit based on _snapTarget, not _snapFrom
        if (_snapTarget >= 1.0 && _currentIndex < screens.length - 1) {
          setState(() {
            _currentIndex++;
            _dragProgress = 0;
          });
        } else if (_snapTarget <= -1.0 && _currentIndex > 0) {
          setState(() {
            _currentIndex--;
            _dragProgress = 0;
          });
        } else {
          setState(() => _dragProgress = 0);
        }
        _snapTarget = 0.0;
      }
    });
  }

  @override
  void dispose() {
    _snapCtrl.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails d, double screenWidth) {
    // cancel any running snap so the finger is always in control
    if (_snapCtrl.isAnimating) _snapCtrl.stop();

    setState(() {
      _dragProgress -= d.delta.dx / screenWidth;
      // Clamp and hard-stop at boundaries so you can't drag into nonexistent pages
      if (_currentIndex == 0) {
        _dragProgress = _dragProgress.clamp(0.0, 1.0);
      } else if (_currentIndex == screens.length - 1) {
        _dragProgress = _dragProgress.clamp(-1.0, 0.0);
      }
      else {
        _dragProgress = _dragProgress.clamp(-1.0, 1.0);
      }
    });
  }

  void _onDragEnd(DragEndDetails d) {
    final velocity =
        d.primaryVelocity ?? 0; // positive = fling right, negative = fling left

    // velocity alone must NOT trigger a page change.
    // Require at least a small drag (8% of screen) AND either threshold OR velocity.
    final hasEnoughDrag = _dragProgress.abs() > 0.08;

    if (hasEnoughDrag && (_dragProgress > 0.35 || velocity < -600)) {
      // Going forward (next page)
      _snapTarget = _currentIndex < screens.length - 1 ? 1.0 : 0.0;
    } else if (hasEnoughDrag && (_dragProgress < -0.35 || velocity > 600)) {
      // Going backward (prev page)
      _snapTarget = _currentIndex > 0 ? -1.0 : 0.0;
    } else {
      // Snap back — not enough drag or velocity
      _snapTarget = 0.0;
    }

    //  always rebuild the animation from current position so it never jumps
    _snapAnim = Tween<double>(
      begin: _dragProgress,
      end: _snapTarget,
    ).animate(CurvedAnimation(parent: _snapCtrl, curve: Curves.easeOutCubic));
    _snapCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    final current = screens[_currentIndex];
    final nextIndex = (_dragProgress > 0 && _currentIndex < screens.length - 1)
        ? _currentIndex + 1
        : (_dragProgress < 0 && _currentIndex > 0)
        ? _currentIndex - 1
        : null;
    final next = nextIndex != null ? screens[nextIndex] : null;

    return Scaffold(
      body: GestureDetector(
        onHorizontalDragUpdate: (d) => _onDragUpdate(d, size.width),
        onHorizontalDragEnd: _onDragEnd,
        child: Stack(
          children: [
            // ── Current screen (always fully visible underneath)
            _ScreenWidget(data: current, size: size),

            // ── Liquid overlay: the incoming screen rendered through ClipPath
            if (next != null && _dragProgress.abs() > 0.001)
              ClipPath(
                clipper: LiquidClipper(
                  progress: _dragProgress.abs(),
                  // goingForward = swiping left → next page enters from RIGHT
                  goingForward: _dragProgress > 0,
                ),
                child: _ScreenWidget(data: next, size: size),
              ),

            // ── Page indicators
            Positioned(
              bottom: 48,
              left: 0,
              right: 0,
              child: _PageIndicator(
                count: screens.length,
                current: _currentIndex,
              ),
            ),

            // ── Skip button
            if (_currentIndex < screens.length - 1)
              Positioned(
                top: 56,
                right: 24,
                child: TextButton(
                  onPressed: () {
                    if (_snapCtrl.isAnimating) _snapCtrl.stop();
                    setState(() {
                      _currentIndex = screens.length - 1;
                      _dragProgress = 0;
                    });
                  },
                  child: const Text(
                    'Skip',
                    style: TextStyle(color: Colors.white60, fontSize: 14),
                  ),
                ),
              ),

            // ── Swipe hint
            if (_currentIndex == 0 && _dragProgress.abs() < 0.05)
              Positioned(
                bottom: 100,
                left: 0,
                right: 0,
                child: const Center(
                  child: Text(
                    '← swipe to continue →',
                    style: TextStyle(color: Colors.white38, fontSize: 13),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// LIQUID CLIPPER — the magic
// ─────────────────────────────────────────────────────────────
class LiquidClipper extends CustomClipper<Path> {
  final double progress; // 0.0 → 1.0
  final bool goingForward; // true = next page, false = prev page

  const LiquidClipper({required this.progress, required this.goingForward});

  @override
  Path getClip(Size size) {
    final W = size.width;
    final H = size.height;

    final eased = _easeInOutCubic(progress);
    // Bulge peaks at mid-animation then collapses → the "liquid" feel
    final bulge = W * 0.25 * sin(eased * pi);

    Path path;

    if (goingForward) {
      // ── Next page enters from the RIGHT edge and sweeps LEFT
      // leading edge starts at W and moves left toward 0
      final x = W * (1.0 - eased);
      final cx = x - bulge; // bulge pushes leftward (ahead of the wave)

      path = Path()
        ..moveTo(W, 0)
        ..lineTo(x, 0)
        ..cubicTo(cx, H * 0.25, cx, H * 0.75, x, H)
        ..lineTo(W, H)
        ..close();
    } else {
      // ── Prev page enters from the LEFT edge and sweeps RIGHT
      // leading edge starts at 0 and moves right toward W
      final x = W * eased;
      final cx = x + bulge; // bulge pushes rightward (ahead of the wave)

      path = Path()
        ..moveTo(0, 0)
        ..lineTo(x, 0)
        ..cubicTo(cx, H * 0.25, cx, H * 0.75, x, H)
        ..lineTo(0, H)
        ..close();
    }

    return path;
  }

  @override
  bool shouldReclip(LiquidClipper old) =>
      old.progress != progress || old.goingForward != goingForward;

  double _easeInOutCubic(double t) {
    return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2;
  }
}

// ─────────────────────────────────────────────────────────────
// SCREEN WIDGET
// ─────────────────────────────────────────────────────────────
class _ScreenWidget extends StatelessWidget {
  final _ScreenData data;
  final Size size;

  const _ScreenWidget({required this.data, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: data.gradient,
        ),
      ),
      child: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(flex: 2),
            Text(data.emoji, style: const TextStyle(fontSize: 80)),
            const SizedBox(height: 28),
            Text(
              data.title,
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              data.subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                height: 1.6,
                color: Colors.white60,
              ),
            ),
            const Spacer(flex: 3),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// PAGE INDICATOR
// ─────────────────────────────────────────────────────────────
class _PageIndicator extends StatelessWidget {
  final int count, current;

  const _PageIndicator({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final active = i == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          width: active ? 24 : 8,
          height: 8,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.white30,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}
