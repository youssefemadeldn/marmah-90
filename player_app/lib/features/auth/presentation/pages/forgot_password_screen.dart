import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/snack_bar_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/widgets/loading_button.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../cubit/forgot_cubit/forgot_cubit.dart';
import '../cubit/forgot_cubit/forgot_cubit_state.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<ForgotCubit, ForgotState>(
      listener: (context, state) {
        if (state is ForgotSuccess) {
          getIt<SnackBarHelper>().showSuccess(l10n.resetLinkSent);
          context.pop();
        }
        if (state is ForgotError) getIt<SnackBarHelper>().showError(state.message);
      },
      builder: (context, state) => Scaffold(
        appBar: AppBar(title: Text(l10n.forgotPassword)),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsetsDirectional.all(AppSpacing.s24),
              children: [
                Text(l10n.forgotPasswordHint, style: AppTextStyles.bodyMedium),
                SizedBox(height: AppSpacing.v16),
                TextFormField(
                  key: ForgotPasswordKeys.emailField,
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(labelText: l10n.email),
                  validator: (v) => (v == null || !v.contains('@')) ? l10n.errorEmail : null,
                ),
                SizedBox(height: AppSpacing.v24),
                LoadingButton(
                  key: ForgotPasswordKeys.submitButton,
                  loading: state is ForgotLoading,
                  label: l10n.sendResetLink,
                  onPressed: () {
                    if (_formKey.currentState!.validate()) context.read<ForgotCubit>().send(_email.text);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
