import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/brand_logo.dart';

import '../../../../core/keys.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../cubit/splash_cubit/splash_cubit.dart';
import '../cubit/splash_cubit/splash_state.dart';

const _ink = AppColors.brandInk;
const _lime = AppColors.brandLime;

/// Animated brand intro. Starts exactly where the native splash ends (the icon tile centred
/// on ink), then lifts the tile, reveals the wordmark and goes on once both the intro and the
/// auth check are done.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  SplashState _auth = const SplashChecking();
  bool _done = false;
  bool _went = false;

  Animation<double> _iv(double a, double b, [Curve curve = Curves.easeOutCubic]) =>
      CurvedAnimation(parent: _c, curve: Interval(a, b, curve: curve));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      _done = true;
      _go();
    });
    context.read<SplashCubit>().check();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go() {
    if (_went || !_done || !mounted) return;
    switch (_auth) {
      case SplashAuthenticated():
        _went = true;
        context.go(AppRoutes.home);
      case SplashUnauthenticated():
        _went = true;
        context.go(AppRoutes.login);
      case SplashChecking():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final lift = _iv(0.22, 0.62);
    final pop = _iv(0.0, 0.35, Curves.easeOutBack);
    final word = _iv(0.38, 0.75);
    final sub = _iv(0.6, 0.95);
    final ring = _iv(0.05, 0.55, Curves.easeOut);
    final rule = _iv(0.5, 0.9);
    return BlocListener<SplashCubit, SplashState>(
      listener: (context, state) {
        _auth = state;
        _go();
      },
      child: Scaffold(
        key: SplashKeys.screen,
        backgroundColor: _ink,
        body: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: Offset(0, -34 * lift.value),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: (1 - ring.value) * 0.55,
                      child: Container(
                        width: 160 + 150 * ring.value,
                        height: 160 + 150 * ring.value,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(36 + 60 * ring.value),
                          border: Border.all(color: _lime, width: 2),
                        ),
                      ),
                    ),
                    Transform.scale(
                      scale: 0.9 + 0.1 * pop.value.clamp(0.0, 1.2),
                      child: const BrandTile(size: 160, scaled: false),
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: Offset(0, 112 + 14 * (1 - word.value)),
                child: Opacity(
                  opacity: word.value,
                  child: Image.asset('assets/brand/wordmark-${ar ? 'arabic' : 'latin'}.png', height: ar ? 40 : 30),
                ),
              ),
              Transform.translate(
                offset: const Offset(0, 164),
                child: Opacity(
                  opacity: sub.value,
                  child: Text(context.l10n.tagline, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.brandMuted)),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 56),
                  child: Container(
                    width: 56 * rule.value,
                    height: 3,
                    decoration: BoxDecoration(color: _lime, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
