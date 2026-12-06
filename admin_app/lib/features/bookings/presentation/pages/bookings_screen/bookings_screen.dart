import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/live/live_slots_service.dart';
import '../../../../../core/router/app_routes.dart';
import '../../../../../core/router/args/cancel_booking_args.dart';
import '../../../../../core/widgets/app_loading_indicator.dart';
import '../../../../../core/widgets/empty_state_widget.dart';
import '../../../../../core/widgets/error_state_widget.dart';
import '../../../domain/entities/admin_booking.dart';
import '../../cubit/bookings_list_cubit/bookings_list_cubit.dart';
import '../../cubit/bookings_list_cubit/bookings_list_state.dart';
import 'booking_card.dart';
import 'bookings_filters.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> with WidgetsBindingObserver {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  // Live list: poll every 30s while the filter is set to today.
  Timer? _pollTimer;
  StreamSubscription<String>? _liveSub;
  Timer? _liveDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    context.read<BookingsListCubit>().load();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) context.read<BookingsListCubit>().loadMore();
    });
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) => _poll());
    _startLive();
    _liveSub = getIt<LiveSlotsService>().slotsChanged.listen(_onLive);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _liveDebounce?.cancel();
    _liveSub?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Connect the live hub and watch today plus the filtered day (when set).
  /// While connected the 30s poll stands down; pokes drive refreshes.
  Future<void> _startLive() async {
    final live = getIt<LiveSlotsService>();
    await live.ensureStarted();
    if (!mounted) return;
    live.watchDay(FormatHelper.pitchNowDate());
    final d = context.read<BookingsListCubit>().date;
    if (d != null) live.watchDay(d);
  }

  // Live poke: refetch the list, debounced so a burst of changes fetches once.
  // A filtered list only refreshes on its own day; the unfiltered list on any day.
  void _onLive(String date) {
    _liveDebounce?.cancel();
    _liveDebounce = Timer(const Duration(seconds: 3), () {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final cubit = context.read<BookingsListCubit>();
      final d = cubit.date;
      if (d == null || LiveSlotsService.topicFor(d) == 'slots-$date') cubit.silentRefresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) context.read<BookingsListCubit>().resumeRefresh();
  }

  void _poll() {
    // Never poll while a sheet, dialog or pushed route covers the list:
    // a mid-action rebuild can destroy an in-progress booking or cancel.
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (getIt<LiveSlotsService>().isConnected) return; // live pokes drive refreshes; poll is the offline fallback
    final cubit = context.read<BookingsListCubit>();
    final d = cubit.date;
    if (d == null) return;
    final today = FormatHelper.pitchNowDate();
    if (d.year == today.year && d.month == today.month && d.day == today.day) cubit.silentRefresh();
  }

  Future<void> _pickDate() async {
    final cubit = context.read<BookingsListCubit>();
    final picked = await showDatePicker(
      context: context,
      initialDate: cubit.date ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      final day = DateTime(picked.year, picked.month, picked.day);
      getIt<LiveSlotsService>().watchDay(day);
      await cubit.load(date: day);
    }
  }

  Future<void> _cancel(AdminBooking b) async {
    final cubit = context.read<BookingsListCubit>();
    final changed = await context.push<bool>(
      AppRoutes.cancelBooking,
      extra: CancelBookingArgs(
        bookingId: b.id,
        customerName: b.customerName,
        customerPhone: b.customerPhone,
        startsAt: b.startsAt,
        endsAt: b.endsAt,
        price: b.price,
      ),
    );
    if (changed == true) await cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<BookingsListCubit>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabBookings)),
      body: SafeArea(
        child: Column(
          children: [
            BlocBuilder<BookingsListCubit, BookingsListState>(
              builder: (context, _) => BookingsFilters(
                searchController: _search,
                date: cubit.date,
                status: cubit.status,
                onSearch: (q) => cubit.load(query: q.trim()),
                onPickDate: _pickDate,
                onClearDate: () => cubit.load(clearDate: true),
                onStatus: (s) => cubit.load(status: s, clearStatus: s == null),
              ),
            ),
            Expanded(
              child: BlocBuilder<BookingsListCubit, BookingsListState>(
                builder: (context, state) => switch (state) {
                  BookingsListInitial() || BookingsListLoading() => const AppLoadingIndicator(),
                  BookingsListError(:final message) => ErrorStateWidget(message: message, onRetry: cubit.load),
                  BookingsListLoaded(:final items) when items.isEmpty =>
                    EmptyStateWidget(icon: LucideIcons.calendarDays, title: l10n.noBookings),
                  BookingsListLoaded(:final items, :final loadingMore) => RefreshIndicator(
                      onRefresh: cubit.load,
                      child: ListView.separated(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsetsDirectional.all(AppSpacing.s16),
                        itemCount: items.length + (loadingMore ? 1 : 0),
                        separatorBuilder: (_, _) => SizedBox(height: AppSpacing.v8),
                        itemBuilder: (_, i) {
                          if (i >= items.length) return const AppLoadingIndicator();
                          final b = items[i];
                          final cancellable = b.status == 'Held' || b.status == 'Confirmed';
                          return BookingCard(
                            booking: b,
                            cancelButtonKey: BookingsKeys.cancelButton(b.id),
                            onCancel: cancellable ? () => _cancel(b) : null,
                          );
                        },
                      ),
                    ),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
