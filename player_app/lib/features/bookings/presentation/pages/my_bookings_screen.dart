import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/dialog_helper.dart';
import '../../../../core/helpers/snack_bar_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/monitoring/monitoring_service.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/router/args/hold_args.dart';
import '../../../../core/widgets/app_loading_indicator.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../../../core/widgets/shell_visibility.dart';
import '../../domain/repositories/bookings_repository.dart';
import '../cubit/my_bookings/my_bookings_cubit.dart';
import '../cubit/my_bookings/my_bookings_state.dart';
import '../widgets/booking_card.dart';
import '../widgets/cancel_section.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class MyBookingsScreen extends StatelessWidget {
  const MyBookingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.tabMyBookings),
          bottom: TabBar(tabs: [
            Tab(key: MyBookingsKeys.upcomingTab, text: l10n.upcoming),
            Tab(key: MyBookingsKeys.pastTab, text: l10n.past),
          ]),
        ),
        body: const TabBarView(children: [_BookingsTab(scope: BookingScope.upcoming), _BookingsTab(scope: BookingScope.past)]),
      ),
    );
  }
}

class _BookingsTab extends StatelessWidget {
  final BookingScope scope;
  const _BookingsTab({required this.scope});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MyBookingsCubit(getIt<BookingsRepository>(), scope)..load(),
      child: _TabBody(scope: scope),
    );
  }
}

class _TabBody extends StatefulWidget {
  final BookingScope scope;
  const _TabBody({required this.scope});

  @override
  State<_TabBody> createState() => _TabBodyState();
}

class _TabBodyState extends State<_TabBody> {
  bool _shownBefore = false;

  /// Reloads the list when this tab comes back on screen.
  ///
  /// The shell keeps this tab built while another tab is showing, so nothing
  /// reloads when the player comes back to it, and a booking confirmed or
  /// cancelled while the tab was hidden leaves the list as it was. The reload
  /// belongs here rather than after confirming, because confirming is only one of
  /// the things that change this list.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = ShellVisibility.indexOf(context) == myBookingsBranch;
    if (shown && !_shownBefore) {
      final cubit = context.read<MyBookingsCubit>();
      // The first show is already loading: the cubit loads when it is created.
      if (cubit.state.status == MyBookingsStatus.loaded ||
          cubit.state.status == MyBookingsStatus.error) {
        cubit.load();
      }
    }
    _shownBefore = shown;
  }

  Future<void> _cancel(BuildContext context, String id) async {
    final l10n = context.l10n;
    final cubit = context.read<MyBookingsCubit>();
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.cancelBooking,
      message: l10n.cancelConfirm,
      confirmLabel: l10n.yes,
      cancelLabel: l10n.no,
    );
    if (!ok) return;
    final error = await cubit.cancel(id);
    getIt<SnackBarHelper>().showInfo(error ?? l10n.bookingCancelledMsg);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<MyBookingsCubit>();
    return BlocBuilder<MyBookingsCubit, MyBookingsState>(
      builder: (context, state) {
        if (state.status == MyBookingsStatus.loading) return const AppLoadingIndicator();
        if (state.status == MyBookingsStatus.error) return ErrorStateWidget(message: state.message ?? '', onRetry: cubit.load);
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: state.items.isEmpty
              ? LayoutBuilder(
                  builder: (context, c) => SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: SizedBox(height: c.maxHeight, child: EmptyStateWidget(icon: LucideIcons.calendarDays, title: l10n.noBookings)),
                  ),
                )
              : NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) cubit.loadMore();
                    return false;
                  },
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsetsDirectional.all(AppSpacing.s16),
                    itemCount: state.items.length,
                    separatorBuilder: (_, _) => SizedBox(height: AppSpacing.v8),
                    itemBuilder: (_, i) {
                      final b = state.items[i];
                      return BookingCard(
                        key: MyBookingsKeys.card(b.id),
                        booking: b,
                        onTap: () {
                          AppAnalytics.event('booking_viewed');
                          context.push(AppRoutes.bookingDetailsPath(b.id));
                        },
                        footer: widget.scope == BookingScope.upcoming
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // A live hold is resumable: the server keeps it until holdExpiresAt,
                                  // so the confirm screen is rebuilt from the booking itself.
                                  if (b.isResumableHold(DateTime.now())) ...[
                                    FilledButton.icon(
                                      key: MyBookingsKeys.resumeHoldButton,
                                      icon: const Icon(LucideIcons.timer),
                                      label: Text(l10n.resumeHold),
                                      onPressed: () async {
                                        AppAnalytics.event('hold_resumed');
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
                                        cubit.load();
                                      },
                                    ),
                                    SizedBox(height: AppSpacing.v8),
                                  ],
                                  CancelSection(booking: b, contactPhone: state.contactPhone, onCancel: () => _cancel(context, b.id)),
                                ],
                              )
                            : null,
                      );
                    },
                  ),
                ),
        );
      },
    );
  }
}
