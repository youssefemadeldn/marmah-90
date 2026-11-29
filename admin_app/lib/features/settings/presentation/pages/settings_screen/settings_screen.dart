import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/snack_bar_helper.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/widgets/app_loading_indicator.dart';
import '../../../../../core/widgets/error_state_widget.dart';
import '../../cubit/settings_cubit/settings_cubit.dart';
import '../../cubit/settings_cubit/settings_state.dart';
import '../../cubit/settings_save_cubit/settings_save_cubit.dart';
import '../../cubit/settings_save_cubit/settings_save_state.dart';
import 'settings_form.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    context.read<SettingsCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocListener<SettingsSaveCubit, SettingsSaveState>(
      listener: (context, state) {
        if (state is SettingsSaveSuccess) {
          getIt<SnackBarHelper>().showSuccess(l10n.settingsSaved);
          context.read<SettingsCubit>().load();
        }
        if (state is SettingsSaveError) getIt<SnackBarHelper>().showError(state.message);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.tabSettings)),
        body: SafeArea(
          child: BlocBuilder<SettingsCubit, SettingsState>(
            builder: (context, state) => switch (state) {
              SettingsInitial() || SettingsLoading() => const AppLoadingIndicator(),
              SettingsError(:final message) => ErrorStateWidget(message: message, onRetry: context.read<SettingsCubit>().load),
              SettingsLoaded(:final settings) => BlocBuilder<SettingsSaveCubit, SettingsSaveState>(
                  builder: (context, saveState) => SettingsForm(
                    key: ValueKey(settings),
                    settings: settings,
                    saving: saveState is SettingsSaveLoading,
                    onSave: context.read<SettingsSaveCubit>().save,
                  ),
                ),
            },
          ),
        ),
      ),
    );
  }
}
