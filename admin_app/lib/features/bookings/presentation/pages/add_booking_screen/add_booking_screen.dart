import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/helpers/snack_bar_helper.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/router/args/add_booking_args.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../cubit/booking_action_cubit/booking_action_cubit.dart';
import '../../cubit/booking_action_cubit/booking_action_state.dart';
import '../../../../../core/widgets/loading_button.dart';

class AddBookingScreen extends StatefulWidget {
  final AddBookingArgs args;
  const AddBookingScreen({super.key, required this.args});

  @override
  State<AddBookingScreen> createState() => _AddBookingScreenState();
}

class _AddBookingScreenState extends State<AddBookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<BookingActionCubit>().create(
          slotId: widget.args.slotId,
          customerName: _name.text.trim(),
          customerPhone: _phone.text.trim(),
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final args = widget.args;
    return BlocConsumer<BookingActionCubit, BookingActionState>(
      listener: (context, state) {
        if (state is BookingActionSuccess) {
          getIt<SnackBarHelper>().showSuccess(l10n.bookingAdded);
          context.pop(true);
        }
        if (state is BookingActionError) getIt<SnackBarHelper>().showError(state.message);
      },
      builder: (context, state) {
        final loading = state is BookingActionLoading;
        return Scaffold(
          appBar: AppBar(title: Text(l10n.addBooking)),
          body: SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: EdgeInsetsDirectional.all(AppSpacing.s16),
                children: [
                  Text(FormatHelper.fullDate(FormatHelper.pitchDateOf(args.startsAt)), style: AppTextStyles.titleMedium),
                  Text(FormatHelper.timeRange(l10n, args.startsAt, args.endsAt), style: AppTextStyles.bodyLarge),
                  Text(FormatHelper.price(l10n, args.price), style: AppTextStyles.bodyMedium),
                  SizedBox(height: AppSpacing.v24),
                  TextFormField(
                    key: AddBookingKeys.customerNameField,
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: l10n.customerName),
                    validator: (v) => (v == null || v.trim().isEmpty) ? l10n.errorRequired : null,
                  ),
                  SizedBox(height: AppSpacing.v16),
                  TextFormField(
                    key: AddBookingKeys.customerPhoneField,
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(labelText: l10n.customerPhone),
                    validator: (v) => (v == null || v.trim().length < 8) ? l10n.errorPhone : null,
                  ),
                  SizedBox(height: AppSpacing.v24),
                  LoadingButton(key: AddBookingKeys.submitButton, onPressed: _submit, loading: loading, label: l10n.confirmBooking),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
