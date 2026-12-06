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
import '../cubit/register_cubit/register_cubit.dart';
import '../cubit/register_cubit/register_cubit_state.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _nickname = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _nickname.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<RegisterCubit>().register(
          fullName: _name.text,
          nickname: _nickname.text,
          phone: _phone.text,
          email: _email.text,
          password: _password.text,
          language: Localizations.localeOf(context).languageCode,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<RegisterCubit, RegisterState>(
      listener: (context, state) {
        if (state is RegisterSuccess) context.go(AppRoutes.home);
        if (state is RegisterError) getIt<SnackBarHelper>().showError(state.message);
      },
      builder: (context, state) {
        final loading = state is RegisterLoading;
        return Scaffold(
          appBar: AppBar(title: Text(l10n.createAccount)),
          body: SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: EdgeInsetsDirectional.all(AppSpacing.s24),
                children: [
                  const Center(child: BrandLogo(width: 150)),
                  SizedBox(height: AppSpacing.v24),
                  TextFormField(
                    key: RegisterKeys.fullNameField,
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: l10n.fullName),
                    validator: (v) => (v == null || v.trim().isEmpty) ? l10n.errorRequired : null,
                  ),
                  SizedBox(height: AppSpacing.v16),
                  TextFormField(
                    key: RegisterKeys.nicknameField,
                    controller: _nickname,
                    decoration: InputDecoration(labelText: l10n.nickname, helperText: l10n.nicknameHint),
                    validator: (v) => (v == null || v.trim().length < 3 || v.trim().length > 20) ? l10n.errorNickname : null,
                  ),
                  SizedBox(height: AppSpacing.v16),
                  TextFormField(
                    key: RegisterKeys.phoneField,
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(labelText: l10n.phone),
                    validator: (v) => (v == null || v.trim().length < 8) ? l10n.errorPhone : null,
                  ),
                  SizedBox(height: AppSpacing.v16),
                  TextFormField(
                    key: RegisterKeys.emailField,
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(labelText: l10n.email),
                    validator: (v) => (v == null || !v.contains('@')) ? l10n.errorEmail : null,
                  ),
                  SizedBox(height: AppSpacing.v16),
                  TextFormField(
                    key: RegisterKeys.passwordField,
                    controller: _password,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l10n.password),
                    validator: (v) => (v == null || v.length < 8) ? l10n.errorPassword : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  SizedBox(height: AppSpacing.v24),
                  LoadingButton(key: RegisterKeys.submitButton, onPressed: _submit, loading: loading, label: l10n.createAccount),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
