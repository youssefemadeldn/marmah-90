import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/dialog_helper.dart';
import '../../../../core/helpers/launch_helper.dart';
import '../../../../core/helpers/media_helper.dart';
import '../../../../core/helpers/snack_bar_helper.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_loading_indicator.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../domain/entities/app_user.dart';
import '../cubit/block_user_cubit/block_user_cubit.dart';
import '../cubit/block_user_cubit/block_user_state.dart';
import '../cubit/users_list_cubit/users_list_cubit.dart';
import '../cubit/users_list_cubit/users_list_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    context.read<UsersListCubit>().load();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) context.read<UsersListCubit>().loadMore();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _toggle(AppUser user) async {
    final l10n = context.l10n;
    final cubit = context.read<BlockUserCubit>();
    final block = !user.isBlocked;
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: block ? l10n.blockUser : l10n.unblockUser,
      message: block ? l10n.blockUserConfirm(user.fullName) : l10n.unblockUserConfirm(user.fullName),
      confirmLabel: block ? l10n.blockUser : l10n.unblockUser,
      cancelLabel: l10n.cancel,
      destructive: block,
    );
    if (ok) await cubit.setBlocked(user.id, block);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final list = context.read<UsersListCubit>();
    return BlocListener<BlockUserCubit, BlockUserState>(
      listener: (context, state) {
        if (state is BlockUserSuccess) list.replace(state.user);
        if (state is BlockUserError) getIt<SnackBarHelper>().showError(state.message);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.tabUsers)),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsetsDirectional.fromSTEB(AppSpacing.s16, AppSpacing.v8, AppSpacing.s16, AppSpacing.v8),
                child: TextField(
                  key: UsersKeys.searchField,
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(hintText: l10n.searchUsers, prefixIcon: const Icon(LucideIcons.search)),
                  onSubmitted: (q) => list.load(query: q.trim()),
                ),
              ),
              Expanded(
                child: BlocBuilder<UsersListCubit, UsersListState>(
                  builder: (context, state) => switch (state) {
                    UsersListInitial() || UsersListLoading() => const AppLoadingIndicator(),
                    UsersListError(:final message) => ErrorStateWidget(message: message, onRetry: list.load),
                    UsersListLoaded(:final items) when items.isEmpty => EmptyStateWidget(icon: LucideIcons.users, title: l10n.noUsers),
                    UsersListLoaded(:final items, :final loadingMore) => RefreshIndicator(
                        onRefresh: list.load,
                        child: ListView.separated(
                          controller: _scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsetsDirectional.all(AppSpacing.s16),
                          itemCount: items.length + (loadingMore ? 1 : 0),
                          separatorBuilder: (_, _) => SizedBox(height: AppSpacing.v8),
                          itemBuilder: (_, i) => i >= items.length ? const AppLoadingIndicator() : _UserCard(user: items[i], onToggle: () => _toggle(items[i])),
                        ),
                      ),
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

class _UserCard extends StatelessWidget {
  final AppUser user;
  final VoidCallback onToggle;
  const _UserCard({required this.user, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      child: Padding(
        padding: EdgeInsetsDirectional.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _MemberAvatar(user: user),
                SizedBox(width: AppSpacing.s12),
                Expanded(child: Text(user.fullName, style: AppTextStyles.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (user.isBlocked) Text(l10n.blocked, style: AppTextStyles.labelSmall.copyWith(color: AppColors.error)),
              ],
            ),
            Text(user.email, style: AppTextStyles.bodySmall),
            Text(l10n.bookingsCount(user.bookingsCount), style: AppTextStyles.bodyMedium),
            Row(
              children: [
                TextButton.icon(
                  key: UsersKeys.callButton(user.id),
                  onPressed: () => LaunchHelper.call(user.phone),
                  icon: const Icon(LucideIcons.phone, size: 18),
                  label: Text(FormatHelper.phone(user.phone)),
                ),
                const Spacer(),
                TextButton(
                  key: UsersKeys.blockButton(user.id),
                  onPressed: onToggle,
                  style: TextButton.styleFrom(foregroundColor: user.isBlocked ? AppColors.primary : AppColors.error),
                  child: Text(user.isBlocked ? l10n.unblockUser : l10n.blockUser),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The member's picture, or their initials where there is none.
///
/// G-MEDIA-04 asks for the same thing on both screens: "the account screen and the users list draw the
/// photo, initials where there is none". The account screen had this; the users list drew no picture at all,
/// so the goal was half built. The key is per member rather than per card (`users.avatar.<id>`) because the
/// question a walk asks is about this person's picture, not about which row it sits in.
class _MemberAvatar extends StatelessWidget {
  final AppUser user;
  const _MemberAvatar({required this.user});

  @override
  Widget build(BuildContext context) {
    final photo = absoluteMediaUrl(user.avatarUrl);
    return ClipOval(
      key: UsersKeys.avatar(user.id),
      child: SizedBox(
        width: 40.r,
        height: 40.r,
        child: photo == null
            ? _initialsTile(user)
            : Image.network(
                photo,
                key: UsersKeys.avatarPhoto(user.id),
                fit: BoxFit.cover,
                // A picture that will not load leaves the initials rather than an empty circle: the list is
                // a list of people, and a hole where a face should be says less than their letters.
                errorBuilder: (_, _, _) => _initialsTile(user),
              ),
      ),
    );
  }

  Widget _initialsTile(AppUser user) => Container(
        color: AppColors.primaryContainer,
        alignment: Alignment.center,
        child: Text(
          _initialsOf(user),
          key: UsersKeys.avatarInitials(user.id),
          style: AppTextStyles.labelSmall.copyWith(color: AppColors.onPrimaryContainer),
        ),
      );
}

/// The letters the card draws when there is no photo, from the name and falling back to the email. The same
/// rule the account screen uses for its own circle.
String _initialsOf(AppUser user) {
  final src = user.fullName.trim().isNotEmpty ? user.fullName.trim() : user.email.trim();
  if (src.isEmpty) return '?';
  final parts = src.split(RegExp(r'[\s@.]+')).where((e) => e.isNotEmpty).toList();
  final first = parts.first.characters.first;
  return (parts.length > 1 ? first + parts[1].characters.first : first).toUpperCase();
}
