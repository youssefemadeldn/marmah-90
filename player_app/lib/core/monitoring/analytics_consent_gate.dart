import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../di/injection_container.dart';
import '../helpers/dialog_helper.dart';
import '../l10n/l10n_extension.dart';
import 'analytics_consent_cubit.dart';

/// Wraps the app and asks for analytics consent once, on first launch,
/// after the first screen settles. The choice can be changed later in Profile.
class AnalyticsConsentGate extends StatefulWidget {
  const AnalyticsConsentGate({super.key, this.child});

  final Widget? child;

  @override
  State<AnalyticsConsentGate> createState() => _AnalyticsConsentGateState();
}

class _AnalyticsConsentGateState extends State<AnalyticsConsentGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAsk());
  }

  Future<void> _maybeAsk() async {
    final cubit = getIt<AnalyticsConsentCubit>();
    if (cubit.state != AnalyticsConsent.unknown) return;
    // Let splash -> login/home navigation and the push prompt settle first.
    await Future<void>.delayed(const Duration(seconds: 3));
    if (!mounted || cubit.state != AnalyticsConsent.unknown) return;
    final l10n = context.l10n;
    final allow = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.analyticsConsentTitle,
      message: l10n.analyticsConsentMessage,
      confirmLabel: l10n.analyticsConsentAllow,
      cancelLabel: l10n.analyticsConsentDecline,
    );
    await cubit.setConsent(allow);
  }

  @override
  Widget build(BuildContext context) => widget.child ?? const SizedBox.shrink();
}
