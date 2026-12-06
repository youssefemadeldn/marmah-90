import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/helpers/snack_bar_helper.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/live/live_slots_service.dart';
import '../../../../../core/router/app_routes.dart';
import '../../../../../core/router/args/add_booking_args.dart';
import '../../../../../core/router/args/cancel_booking_args.dart';
import '../../../../../core/router/args/slot_editor_args.dart';
import '../../../../../core/widgets/app_loading_indicator.dart';
import '../../../../../core/widgets/error_state_widget.dart';
import '../../../domain/entities/schedule_slot.dart';
import '../../cubit/schedule_action_cubit/schedule_action_cubit.dart';
import '../../cubit/schedule_action_cubit/schedule_action_state.dart';
import '../../cubit/schedule_list_cubit/schedule_list_cubit.dart';
import '../../cubit/schedule_list_cubit/schedule_list_state.dart';
import 'price_sheet.dart';
import 'schedule_body.dart';
import 'schedule_date_bar.dart';
import 'schedule_slot_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> with WidgetsBindingObserver {
  // Live board: poll every 30s while viewing today; statuses also repaint with each tick.
  Timer? _pollTimer;
  StreamSubscription<String>? _liveSub;
  StreamSubscription<ScheduleListState>? _listSub;
  Timer? _liveDebounce;
  DateTime? _watchedDay;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    context.read<ScheduleListCubit>().load();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) => _poll());
    _startLive();
    _liveSub = getIt<LiveSlotsService>().slotsChanged.listen(_onLive);
    _listSub = context.read<ScheduleListCubit>().stream.listen((s) {
      if (s is ScheduleListLoaded) _watchDay(s.date);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _liveDebounce?.cancel();
    _liveSub?.cancel();
    _listSub?.cancel();
    super.dispose();
  }

  /// Connect the live hub and watch the day on screen. While connected the 30s
  /// poll stands down; pokes drive refreshes and the poll is the fallback.
  Future<void> _startLive() async {
    final live = getIt<LiveSlotsService>();
    await live.ensureStarted();
    if (!mounted) return;
    final s = context.read<ScheduleListCubit>().state;
    if (s is ScheduleListLoaded) _watchDay(s.date);
  }

  void _watchDay(DateTime date) {
    final live = getIt<LiveSlotsService>();
    final old = _watchedDay;
    if (old != null && old != date) live.unwatchDay(old);
    _watchedDay = date;
    live.watchDay(date);
  }

  // Live poke: refetch the visible day, debounced so a burst of changes fetches once.
  void _onLive(String date) {
    _liveDebounce?.cancel();
    _liveDebounce = Timer(const Duration(seconds: 3), () {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final cubit = context.read<ScheduleListCubit>();
      final s = cubit.state;
      if (s is ScheduleListLoaded && LiveSlotsService.topicFor(s.date) == 'slots-$date') cubit.silentRefresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) context.read<ScheduleListCubit>().resumeRefresh();
  }

  void _poll() {
    // Never poll while a sheet, dialog or pushed route covers the board:
    // a mid-action rebuild can destroy an in-progress booking or edit.
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (getIt<LiveSlotsService>().isConnected) return; // live pokes drive refreshes; poll is the offline fallback
    final cubit = context.read<ScheduleListCubit>();
    if (cubit.state is! ScheduleListLoaded) return;
    final today = FormatHelper.pitchNowDate();
    final d = cubit.date;
    if (d.year == today.year && d.month == today.month && d.day == today.day) cubit.silentRefresh();
  }

  Future<void> _reload() => context.read<ScheduleListCubit>().load();

  Future<void> _push(String route, Object args) async {
    final changed = await context.push<bool>(route, extra: args);
    if (changed == true && mounted) await _reload();
  }

  Future<void> _onAction(ScheduleSlot slot, SlotAction action) async {
    final actions = context.read<ScheduleActionCubit>();
    switch (action) {
      case SlotAction.book:
        await _push(AppRoutes.addBooking,
            AddBookingArgs(slotId: slot.id, startsAt: slot.startsAt, endsAt: slot.endsAt, price: slot.price));
      case SlotAction.cancelBooking:
        final b = slot.booking!;
        await _push(
          AppRoutes.cancelBooking,
          CancelBookingArgs(
            bookingId: b.id,
            customerName: b.customerName,
            customerPhone: b.customerPhone,
            startsAt: slot.startsAt,
            endsAt: slot.endsAt,
            price: slot.price,
          ),
        );
      case SlotAction.close:
        await actions.setClosed(slot.id, true);
      case SlotAction.reopen:
        await actions.setClosed(slot.id, false);
      case SlotAction.editPrice:
        final price = await PriceSheet.show(context, slot.price);
        if (price != null) await actions.setPrice(slot.id, price);
      case SlotAction.edit:
        await _push(
          AppRoutes.slotEditor,
          SlotEditorArgs(
            date: slot.businessDate,
            slotId: slot.id,
            startsAt: slot.startsAt,
            endsAt: slot.endsAt,
            price: slot.price,
            isClosed: slot.isClosed,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final listCubit = context.read<ScheduleListCubit>();
    return BlocListener<ScheduleActionCubit, ScheduleActionState>(
      listener: (context, state) {
        if (state is ScheduleActionSuccess) _reload();
        if (state is ScheduleActionError) getIt<SnackBarHelper>().showError(state.message);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.tabSchedule),
          actions: [
            IconButton(
              key: ScheduleKeys.generateButton,
              tooltip: l10n.generateAndPrices,
              icon: const Icon(LucideIcons.wandSparkles),
              onPressed: () => _push(AppRoutes.generatePrices, listCubit.date),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          key: ScheduleKeys.addSlotFab,
          tooltip: l10n.addSlot,
          onPressed: () => _push(AppRoutes.slotEditor, SlotEditorArgs(date: listCubit.date)),
          child: const Icon(LucideIcons.plus),
        ),
        body: SafeArea(
          child: Column(
            children: [
              BlocBuilder<ScheduleListCubit, ScheduleListState>(
                buildWhen: (_, _) => true,
                builder: (context, state) => ScheduleDateBar(date: listCubit.date, onChanged: listCubit.load),
              ),
              Expanded(
                child: BlocBuilder<ScheduleListCubit, ScheduleListState>(
                  builder: (context, state) => switch (state) {
                    ScheduleListInitial() || ScheduleListLoading() => const AppLoadingIndicator(),
                    ScheduleListError(:final message) => ErrorStateWidget(message: message, onRetry: _reload),
                    ScheduleListLoaded(:final slots) => ScheduleBody(slots: slots, onRefresh: _reload, onAction: _onAction),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
