import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/bottom_sheet_helper.dart';
import '../../../../../core/helpers/snack_bar_helper.dart';
import '../../../../../core/helpers/dialog_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/live/live_slots_service.dart';
import '../../../../../core/push/push_service.dart';
import '../../../../../core/monitoring/monitoring_service.dart';
import '../../../../../core/router/app_routes.dart';
import '../../../../../core/router/args/hold_args.dart';
import '../../../../../core/storage/secure_storage_helper.dart';
import '../../../../profile/domain/repositories/profile_repository.dart';
import '../../../../../core/widgets/app_loading_indicator.dart';
import '../../../../../core/widgets/empty_state_widget.dart';
import '../../../../../core/widgets/error_state_widget.dart';
import '../../../domain/entities/slot.dart';
import '../../cubit/hold_cubit/hold_cubit.dart';
import '../../cubit/hold_cubit/hold_state.dart';
import '../../cubit/slots_cubit/slots_cubit.dart';
import '../../cubit/slots_cubit/slots_state.dart';
import 'home_date_strip.dart';
import 'hold_banner.dart';
import 'report_photo_sheet.dart';
import 'slot_card.dart';
import 'slot_details_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HomeScreen extends StatefulWidget {
  /// The club whose board this is. Null only for the legacy single-club entry, which the router no
  /// longer uses.
  final String? clubId;
  const HomeScreen({super.key, this.clubId});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  // Live status: poll every 30s while viewing today, repaint every 15s so time-based
  // chip flips (available -> playing now -> ended) land on the minute between polls.
  Timer? _pollTimer;
  Timer? _tickTimer;
  Timer? _slotsPushDebounce;
  StreamSubscription<String>? _slotsPushSub;
  StreamSubscription<String>? _liveSub;

  /// Bumped on every live poke / fallback poll so the hold banner refetches.
  int _bannerTick = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    context.read<SlotsCubit>().load(clubId: widget.clubId).then((_) {
      if (mounted) {
        _subscribeTopics();
        _startLive();
        _nicknamePrompt();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _pushSetup());
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) => _poll());
    _tickTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
    _slotsPushSub = getIt<PushService>().slotsChanged.listen(_onSlotsPush);
    _liveSub = getIt<LiveSlotsService>().slotsChanged.listen(_onSlotsPush);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _tickTimer?.cancel();
    _slotsPushDebounce?.cancel();
    _slotsPushSub?.cancel();
    _liveSub?.cancel();
    super.dispose();
  }

  Future<void> _subscribeTopics() async {
    final s = context.read<SlotsCubit>().state;
    final clubId = widget.clubId;
    if (clubId == null) return;
    if (s is SlotsLoaded) {
      await getIt<PushService>().subscribeToSlotDays(clubId, s.days.map((d) => d.date).toList());
    }
  }

  /// Connect the live hub and join the visible day groups. Pokes then arrive on
  /// [LiveSlotsService.slotsChanged]; while connected, the 30s poll stands down.
  Future<void> _startLive() async {
    final live = getIt<LiveSlotsService>();
    await live.ensureStarted();
    if (!mounted) return;
    final s = context.read<SlotsCubit>().state;
    final clubId = widget.clubId;
    if (clubId == null) return;
    if (s is SlotsLoaded) await live.syncDay(clubId, PushService.dayOf(s.selected));
  }

  /// Changing the day moves the live feed with the screen: the day being left is left, the day
  /// being shown is joined, so the connection never holds more than the one day in front of the
  /// player.
  void _selectDay(DateTime day, SlotsCubit cubit) {
    cubit.select(day);
    final clubId = widget.clubId;
    if (clubId != null) getIt<LiveSlotsService>().syncDay(clubId, PushService.dayOf(day));
  }

  /// One-time ask for existing users who registered before nicknames existed.
  Future<void> _nicknamePrompt() async {
    final storage = getIt<SecureStorageHelper>();
    if (await storage.getString('nickname_prompted') != null) return;
    await storage.saveString('nickname_prompted', '1');
    final result = await getIt<ProfileRepository>().get();
    if (!mounted) return;
    result.fold((_) {}, (p) async {
      if (p.nickname != null || !mounted) return;
      final l10n = context.l10n;
      final ok = await getIt<DialogHelper>().showConfirmDialog(
        title: l10n.nicknamePromptTitle,
        message: l10n.nicknamePromptMessage,
        confirmLabel: l10n.nicknamePromptAction,
        cancelLabel: l10n.pushPromptLater,
      );
      if (ok && mounted) await context.push(AppRoutes.profile);
    });
  }

  /// True while a sheet, dialog or pushed route (hold flow, profile, ...) sits on top of home.
  /// Polling must never fire then: a mid-booking rebuild can destroy the flow.
  bool get _covered => !mounted || ModalRoute.of(context)?.isCurrent != true;

  // Silent slots_changed push or live poke: refetch the visible day, debounced so a burst of changes fetches once.
  void _onSlotsPush(String date) {
    _slotsPushDebounce?.cancel();
    _slotsPushDebounce = Timer(const Duration(seconds: 5), () {
      if (_covered) return;
      final cubit = context.read<SlotsCubit>();
      final s = cubit.state;
      if (s is SlotsLoaded && PushService.dayOf(s.selected) == date) cubit.silentRefresh();
      setState(() => _bannerTick++);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) context.read<SlotsCubit>().resumeRefresh();
  }

  void _poll() {
    if (_covered) return;
    // Live pokes drive refreshes; the poll is the fallback for when the connection is down, and
    // for when the day's group was refused, because a connection that is not watching this day
    // is not a live board.
    if (getIt<LiveSlotsService>().isWatching) return;
    final cubit = context.read<SlotsCubit>();
    final s = cubit.state;
    if (s is! SlotsLoaded || s.days.isEmpty) return;
    final today = s.days.first.date;
    final viewingToday =
        s.selected.year == today.year && s.selected.month == today.month && s.selected.day == today.day;
    if (viewingToday) {
      cubit.silentRefresh();
      setState(() => _bannerTick++);
    }
  }

  /// First launch after login: explain, then ask. Already allowed: just re-register the token.
  Future<void> _pushSetup() async {
    final push = getIt<PushService>();
    final status = await push.permission();
    if (status == PushPermission.granted) return push.syncIfGranted();
    if (status != PushPermission.notAsked || await push.wasPrompted() || !mounted) return;
    final l10n = context.l10n;
    await push.markPrompted();
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.pushPromptTitle,
      message: l10n.pushPromptMessage,
      confirmLabel: l10n.pushPromptAllow,
      cancelLabel: l10n.pushPromptLater,
    );
    if (ok) await push.requestAndRegister();
  }

  void _openSheet(Slot slot, DateTime date) {
    AppAnalytics.event('slot_details_opened', {'price_egp': slot.price, 'time_slot': slot.startsAt.hour});
    BottomSheetHelper.showAppBottomSheet<void>(
      context,
      BlocProvider.value(value: context.read<HoldCubit>(), child: SlotDetailsSheet(slot: slot, date: date)),
    );
  }

  /// A long-press on another player's photo. The sheet names the picture the card is drawing; when it
  /// reports, the board refetches and the picture is gone because the server left it out. Nothing is
  /// hidden here first: an optimistic hide would prove nothing about the read that matters.
  Future<void> _reportPhoto(Slot slot) async {
    if (slot.bookedByAvatarAssetId == null) return;
    final reported = await BottomSheetHelper.showAppBottomSheet<bool>(
      context,
      ReportPhotoSheet(slot: slot),
    );
    if (reported == true && mounted) await context.read<SlotsCubit>().silentRefresh();
  }

  Future<void> _onHold(HoldState state) async {
    final slots = context.read<SlotsCubit>();
    // The sheet closes itself (see SlotDetailsSheet). Never pop the root navigator from here:
    // the sheet lives on the shell branch navigator, so a root pop removes the whole app screen.
    if (state is HoldSuccess) {
      final b = state.booking;
      await context.push<void>(
        AppRoutes.hold,
        extra: HoldArgs(bookingId: b.id, holdExpiresAt: b.holdExpiresAt, startsAt: b.startsAt, endsAt: b.endsAt, price: b.price),
      );
      if (mounted) {
        setState(() => _bannerTick++);
        await slots.resumeRefresh();
      }
    }
    if (state is HoldError) {
      getIt<SnackBarHelper>().showError(state.message);
      if (state.errorCode == 'SLOT_NOT_AVAILABLE') await slots.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<SlotsCubit>();
    return BlocListener<HoldCubit, HoldState>(
      listener: (context, state) => _onHold(state),
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.tabHome)),
        body: SafeArea(
          child: BlocBuilder<SlotsCubit, SlotsState>(
            builder: (context, state) => switch (state) {
              SlotsInitial() || SlotsLoading() => const AppLoadingIndicator(),
              SlotsError(:final message) => ErrorStateWidget(message: message, onRetry: cubit.refresh),
              SlotsLoaded() => Column(
                  children: [
                    SizedBox(height: AppSpacing.v8),
                    HoldBanner(
                      key: HomeKeys.holdBanner,
                      refreshTick: _bannerTick,
                      onResume: (b) async {
                        AppAnalytics.event('hold_resumed_from_banner', {'booking_id': b.id});
                        await context.push<void>(
                          AppRoutes.hold,
                          extra: HoldArgs(
                            bookingId: b.id,
                            holdExpiresAt: b.holdExpiresAt!,
                            startsAt: b.startsAt,
                            endsAt: b.endsAt,
                            price: b.price,
                          ),
                        );
                        if (mounted) {
                          setState(() => _bannerTick++);
                          await cubit.resumeRefresh();
                        }
                      },
                    ),
                    HomeDateStrip(key: HomeKeys.dateStrip, days: state.days, selected: state.selected, onSelect: (day) => _selectDay(day, cubit)),
                    SizedBox(height: AppSpacing.v8),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: cubit.refresh,
                        child: state.slots.isEmpty
                            ? LayoutBuilder(
                                builder: (context, c) => SingleChildScrollView(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  child: SizedBox(height: c.maxHeight, child: EmptyStateWidget(icon: LucideIcons.calendarX, title: l10n.noSlotsToday)),
                                ),
                              )
                            : ListView.separated(
                                key: HomeKeys.slotList,
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: EdgeInsetsDirectional.all(AppSpacing.s16),
                                itemCount: state.slots.length,
                                separatorBuilder: (_, _) => SizedBox(height: AppSpacing.v8),
                                itemBuilder: (_, i) {
                                  final slot = state.slots[i];
                                  return SlotCard(
                                    key: HomeKeys.slotCard(slot.id),
                                    slot: slot,
                                    onTap: slot.status == SlotStatus.available ? () => _openSheet(slot, state.selected) : null,
                                    onReportPhoto: slot.bookedByAvatarAssetId == null ? null : () => _reportPhoto(slot),
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
            },
          ),
        ),
      ),
    );
  }
}
