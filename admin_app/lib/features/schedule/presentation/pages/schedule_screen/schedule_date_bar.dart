import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';

/// Horizontal date cards (same look as the player home strip) plus a calendar button for
/// jumping to any date. The strip covers a week back and 90 days ahead of today, or of the
/// selected date when it falls outside that range.
class ScheduleDateBar extends StatefulWidget {
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  const ScheduleDateBar({super.key, required this.date, required this.onChanged});

  @override
  State<ScheduleDateBar> createState() => _ScheduleDateBarState();
}

class _ScheduleDateBarState extends State<ScheduleDateBar> {
  static const _back = 7;
  static const _count = 97;
  final _controller = ScrollController();
  late DateTime _start = _startFor(widget.date);

  DateTime _startFor(DateTime selected) {
    final today = FormatHelper.pitchNowDate();
    final base = selected.isBefore(today.subtract(const Duration(days: _back))) || selected.isAfter(today.add(const Duration(days: _count - _back - 1)))
        ? selected
        : today;
    return DateTime(base.year, base.month, base.day - _back);
  }

  double get _itemExtent => 60.w + AppSpacing.s8;

  int _indexOf(DateTime d) => DateTime(d.year, d.month, d.day).difference(_start).inDays.clamp(0, _count - 1);

  void _scrollToSelected({bool animate = false}) {
    if (!_controller.hasClients) return;
    final viewport = _controller.position.viewportDimension;
    final target = (_indexOf(widget.date) * _itemExtent - (viewport - 60.w) / 2).clamp(0.0, _controller.position.maxScrollExtent);
    animate ? _controller.animateTo(target, duration: const Duration(milliseconds: 250), curve: Curves.easeOut) : _controller.jumpTo(target);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  @override
  void didUpdateWidget(ScheduleDateBar old) {
    super.didUpdateWidget(old);
    if (old.date != widget.date) {
      final before = _start;
      _start = _startFor(widget.date);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected(animate: before == _start));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.date,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );
    if (picked != null) widget.onChanged(DateTime(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(start: AppSpacing.s16, end: AppSpacing.s8, top: AppSpacing.v8),
          child: Row(
            children: [
              Expanded(child: Text(FormatHelper.fullDate(widget.date), style: AppTextStyles.titleMedium)),
              IconButton(key: ScheduleKeys.calendarButton, icon: const Icon(LucideIcons.calendar), onPressed: _pick),
            ],
          ),
        ),
        SizedBox(
          height: 84.h,
          child: ListView.separated(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            padding: EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.s16),
            itemCount: _count,
            separatorBuilder: (_, _) => SizedBox(width: AppSpacing.s8),
            itemBuilder: (_, i) {
              final day = DateTime(_start.year, _start.month, _start.day + i);
              final isSelected = day == DateTime(widget.date.year, widget.date.month, widget.date.day);
              return GestureDetector(
                key: ScheduleKeys.dayTab(day),
                onTap: () => widget.onChanged(day),
                child: Container(
                  width: 60.w,
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(16.r),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        FormatHelper.weekday(day),
                        style: AppTextStyles.labelSmall.copyWith(color: isSelected ? AppColors.onPrimary : AppColors.textSecondary),
                      ),
                      Text(
                        FormatHelper.dayNumber(day),
                        style: AppTextStyles.titleLarge.copyWith(color: isSelected ? AppColors.onPrimary : AppColors.textPrimary),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
