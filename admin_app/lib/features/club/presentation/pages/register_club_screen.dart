import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/snack_bar_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/loading_button.dart';
import '../../data/club_api.dart';
import '../../domain/entities/club_request_receipt.dart';

/// Register Your Club: the one write anyone on the internet may make. It collects what the backend
/// asks for and nothing else, and the confirmation states the two business day commitment the
/// design promises. Reachable from the sign-in screen, because an applicant has no account yet.
class RegisterClubScreen extends StatefulWidget {
  const RegisterClubScreen({super.key});

  @override
  State<RegisterClubScreen> createState() => _RegisterClubScreenState();
}

class _RegisterClubScreenState extends State<RegisterClubScreen> {
  final _formKey = GlobalKey<FormState>();
  final _clubName = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _contactName = TextEditingController();
  final _contactEmail = TextEditingController();
  final _note = TextEditingController();

  bool _submitting = false;
  ClubRequestReceipt? _receipt;

  @override
  void dispose() {
    for (final c in [_clubName, _phone, _address, _city, _contactName, _contactEmail, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _submitting) return;
    setState(() => _submitting = true);
    final result = await ClubApi(getIt<ApiManager>()).submitRequest(
      clubName: _clubName.text.trim(),
      contactPhone: _phone.text.trim(),
      addressLine: _address.text.trim(),
      city: _city.text.trim(),
      contactName: _contactName.text.trim(),
      contactEmail: _contactEmail.text.trim(),
      note: _note.text,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    result.fold(
      (_) => getIt<SnackBarHelper>().showError(context.l10n.registerClubFailed),
      (receipt) => setState(() => _receipt = receipt),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final receipt = _receipt;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.registerClubTitle)),
      body: SafeArea(
        child: receipt != null
            ? _Confirmation(receipt: receipt)
            : SingleChildScrollView(
                padding: EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.s24, vertical: AppSpacing.v16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l10n.registerClubIntro, style: AppTextStyles.bodyMedium),
                      SizedBox(height: AppSpacing.v24),
                      _Field(
                        fieldKey: RegisterClubKeys.clubName,
                        controller: _clubName,
                        label: l10n.clubName,
                        isRequired: true,
                      ),
                      _Field(
                        fieldKey: RegisterClubKeys.phone,
                        controller: _phone,
                        label: l10n.contactPhone,
                        keyboardType: TextInputType.phone,
                        isRequired: true,
                      ),
                      _Field(
                        fieldKey: RegisterClubKeys.address,
                        controller: _address,
                        label: l10n.clubAddressLine,
                        isRequired: true,
                      ),
                      _Field(
                        fieldKey: RegisterClubKeys.city,
                        controller: _city,
                        label: l10n.clubCity,
                        isRequired: true,
                      ),
                      _Field(
                        fieldKey: RegisterClubKeys.contactName,
                        controller: _contactName,
                        label: l10n.clubContactName,
                        isRequired: true,
                      ),
                      _Field(
                        fieldKey: RegisterClubKeys.contactEmail,
                        controller: _contactEmail,
                        label: l10n.clubContactEmail,
                        keyboardType: TextInputType.emailAddress,
                        isRequired: true,
                        isEmail: true,
                      ),
                      _Field(
                        fieldKey: RegisterClubKeys.note,
                        controller: _note,
                        label: l10n.clubNoteOptional,
                        maxLines: 3,
                      ),
                      SizedBox(height: AppSpacing.v24),
                      LoadingButton(
                        key: RegisterClubKeys.submit,
                        onPressed: _submit,
                        loading: _submitting,
                        label: l10n.registerClubSubmit,
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _Confirmation extends StatelessWidget {
  final ClubRequestReceipt receipt;
  const _Confirmation({required this.receipt});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.registerClubDoneTitle, style: AppTextStyles.headlineSmall, textAlign: TextAlign.center),
            SizedBox(height: AppSpacing.v12),
            Text(l10n.registerClubDoneBody(receipt.responseDays), style: AppTextStyles.bodyMedium, textAlign: TextAlign.center),
            SizedBox(height: AppSpacing.v32),
            TextButton(
              key: RegisterClubKeys.backToSignIn,
              onPressed: () => context.go(AppRoutes.login),
              child: Text(l10n.backToSignIn),
            ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final Key fieldKey;
  final TextEditingController controller;
  final String label;
  final bool isRequired;
  final bool isEmail;
  final int maxLines;
  final TextInputType? keyboardType;

  const _Field({
    required this.fieldKey,
    required this.controller,
    required this.label,
    this.isRequired = false,
    this.isEmail = false,
    this.maxLines = 1,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: AppSpacing.v16),
      child: TextFormField(
        key: fieldKey,
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(labelText: label),
        validator: (v) {
          final value = v?.trim() ?? '';
          if (isRequired && value.isEmpty) return l10n.errorRequired;
          if (isEmail && value.isNotEmpty && !value.contains('@')) return l10n.errorEmail;
          return null;
        },
      ),
    );
  }
}
