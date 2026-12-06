import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/snack_bar_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/brand_logo.dart';
import '../../../../core/widgets/loading_button.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../cubit/login_cubit/login_cubit.dart';
import '../cubit/login_cubit/login_cubit_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) context.read<LoginCubit>().login(_email.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<LoginCubit, LoginState>(
      listener: (context, state) {
        if (state is LoginSuccess) context.go(AppRoutes.home);
        if (state is LoginError) getIt<SnackBarHelper>().showError(state.message);
      },
      builder: (context, state) {
        final loading = state is LoginLoading;
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.s24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: BrandLogo(width: 200)),
                      SizedBox(height: AppSpacing.v12),
                      Text(l10n.tagline, style: AppTextStyles.bodyMedium, textAlign: TextAlign.center),
                      SizedBox(height: AppSpacing.v32),
                      TextFormField(
                        key: LoginKeys.emailField,
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: InputDecoration(labelText: l10n.email),
                        validator: (v) => (v == null || !v.contains('@')) ? l10n.errorEmail : null,
                      ),
                      SizedBox(height: AppSpacing.v16),
                      TextFormField(
                        key: LoginKeys.passwordField,
                        controller: _password,
                        obscureText: _obscure,
                        autofillHints: const [AutofillHints.password],
                        decoration: InputDecoration(
                          labelText: l10n.password,
                          suffixIcon: IconButton(
                            key: LoginKeys.passwordVisibilityToggle,
                            icon: Icon(_obscure ? LucideIcons.eyeOff : LucideIcons.eye),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: (v) => (v == null || v.isEmpty) ? l10n.errorRequired : null,
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          key: LoginKeys.forgotPasswordButton,
                          onPressed: () => context.push(AppRoutes.forgotPassword),
                          child: Text(l10n.forgotPassword),
                        ),
                      ),
                      SizedBox(height: AppSpacing.v8),
                      LoadingButton(key: LoginKeys.signInButton, onPressed: _submit, loading: loading, label: l10n.signIn),
                      SizedBox(height: AppSpacing.v12),
                      OutlinedButton(
                        key: LoginKeys.createAccountButton,
                        onPressed: () => context.push(AppRoutes.register),
                        child: Text(l10n.createAccount),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
