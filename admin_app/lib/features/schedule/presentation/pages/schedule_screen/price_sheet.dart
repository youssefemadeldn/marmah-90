import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/helpers/bottom_sheet_helper.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/theme/app_text_styles.dart';

class PriceSheet extends StatefulWidget {
  final double initial;
  const PriceSheet({super.key, required this.initial});

  static Future<double?> show(BuildContext context, double initial) =>
      BottomSheetHelper.showAppBottomSheet<double>(context, PriceSheet(initial: initial));

  @override
  State<PriceSheet> createState() => _PriceSheetState();
}

class _PriceSheetState extends State<PriceSheet> {
  late final TextEditingController _controller = TextEditingController(text: FormatHelper.priceAmount(widget.initial));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = double.tryParse(_controller.text.trim());
    if (value != null && value >= 0) Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsetsDirectional.all(AppSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.editPrice, style: AppTextStyles.titleLarge),
          SizedBox(height: AppSpacing.v16),
          TextField(
            key: PriceSheetKeys.priceField,
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.priceLabel),
            onSubmitted: (_) => _save(),
          ),
          SizedBox(height: AppSpacing.v16),
          ElevatedButton(
            key: PriceSheetKeys.saveButton,
            onPressed: _save,
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }
}
