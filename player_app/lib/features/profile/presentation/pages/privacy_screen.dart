import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/keys.dart';
import '../../../../core/helpers/launch_helper.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/theme/app_text_styles.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final paragraphs = [
      l10n.privacyP1,
      l10n.privacyP2,
      l10n.privacyP3,
      l10n.privacyP4,
      l10n.privacyP5,
      l10n.privacyP6,
    ];
    return Scaffold(
      key: PrivacyKeys.screen,
      appBar: AppBar(title: Text(l10n.privacyTitle)),
      body: SafeArea(
        child: ListView.separated(
          padding: EdgeInsetsDirectional.all(AppSpacing.s16),
          itemCount: paragraphs.length + 1,
          separatorBuilder: (_, _) => SizedBox(height: AppSpacing.v8),
          itemBuilder: (context, i) {
            if (i == paragraphs.length) {
              return Padding(
                padding: EdgeInsetsDirectional.only(top: AppSpacing.v8),
                child: OutlinedButton.icon(
                  onPressed: LaunchHelper.openPrivacyPolicy,
                  icon: const Icon(LucideIcons.externalLink),
                  label: Text(l10n.privacyOpenFull),
                ),
              );
            }
            return Text(paragraphs[i], style: AppTextStyles.bodyMedium);
          },
        ),
      ),
    );
  }
}
