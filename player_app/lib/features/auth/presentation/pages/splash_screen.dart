import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/keys.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../cubit/splash_cubit/splash_cubit.dart';
import '../cubit/splash_cubit/splash_state.dart';
import '../widgets/pitch_splash.dart';

const _ink = AppColors.brandInk;

/// The launch screen: the ink field with the mark, then the pitch draws on around it.
///
/// The first frame is deliberately the static composition the OS launch screen was already
/// showing, so the handover between them is invisible. The draw-on starts on the frame after
/// it, and the screen only leaves once the sequence has finished and the auth check is back.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: kSplashDrawMs),
  );

  /// Only runs when the auth check outlasts the sequence, so a slow check holds the settled
  /// frame and breathes the centre circle instead of looping the draw or showing a spinner.
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  SplashState _auth = const SplashChecking();
  bool _went = false;

  @override
  void initState() {
    super.initState();
    context.read<SplashCubit>().check();
    // Wait for the frame after this one, so frame one is the static composition.
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    if (!mounted) return;

    // The mark is the one asset the handover depends on. Decode it before the pitch starts
    // so the tile cannot arrive a frame or two late and pop in.
    await precacheImage(const AssetImage('assets/brand/icon.png'), context);
    if (!mounted) return;

    if (MediaQuery.of(context).disableAnimations) {
      _draw.value = 1;
      _go();
      return;
    }

    await _draw.forward().orCancel.catchError((Object _) {});
    if (!mounted) return;
    if (_auth is SplashChecking) _pulse.repeat(reverse: true);
    _go();
  }

  void _go() {
    if (_went || !mounted || _draw.value < 1) return;
    switch (_auth) {
      case SplashAuthenticated():
        _went = true;
        _pulse.stop();
        context.go(AppRoutes.home);
      case SplashUnauthenticated():
        _went = true;
        _pulse.stop();
        context.go(AppRoutes.login);
      case SplashChecking():
        break;
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SplashCubit, SplashState>(
      listener: (context, state) {
        _auth = state;
        _go();
      },
      child: Scaffold(
        key: SplashKeys.screen,
        backgroundColor: _ink,
        body: AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[_draw, _pulse]),
          builder: (context, _) => PitchSplashFrame(
            progress: _draw.value,
            subtitle: context.l10n.tagline,
            pulse: _pulse.isAnimating ? 0.45 + 0.55 * _pulse.value : 1,
          ),
        ),
      ),
    );
  }
}
