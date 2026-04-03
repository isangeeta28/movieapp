import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../network/api_client.dart';
import '../../models/models.dart';
import '../controllers/user_list_controller.dart';
import '../providers/directory_providers.dart';
import 'create_user_screen.dart';
import 'movie_list_screen.dart';
import '../widgets/reconnecting_banner.dart';

class UserListScreen extends ConsumerStatefulWidget {
  const UserListScreen({super.key});

  @override
  ConsumerState<UserListScreen> createState() => _UserListScreenState();
}

class _UserListScreenState extends ConsumerState<UserListScreen> {
  final _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final m = _controller.position;
    if (m.maxScrollExtent <= 0) return;
    if (m.pixels > m.maxScrollExtent - 260) {
      ref.read(userListControllerProvider.notifier).loadMore();
    }
  }

  
  Future<void> _prefetchUntilScrollable() async {
    final notifier = ref.read(userListControllerProvider.notifier);
    for (var i = 0; i < 8; i++) {
      if (!mounted) return;
      if (!notifier.hasMorePages) return;
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_controller.hasClients) return;
      final extent = _controller.position.maxScrollExtent;
      if (extent > 64) return;
      await notifier.loadMore();
    }
  }

  void _schedulePrefetchIfShortList() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _prefetchUntilScrollable();
    });
  }

  List<UserListItem> _mergeDirectory(List<UserListItem> locals, List<UserListItem> api) {
    final remoteIds = <int>{};
    for (final l in locals) {
      final r = int.tryParse(l.remoteIdStr ?? '');
      if (r != null) remoteIds.add(r);
    }
    return [...locals, ...api.where((a) => !remoteIds.contains(a.id))];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final users = ref.watch(userListControllerProvider);
    final localAsync = ref.watch(localDirectoryUsersProvider);
    final localItems = localAsync.valueOrNull ?? const <UserListItem>[];
    final apiItems = users.asData?.value ?? const <UserListItem>[];
    final items = _mergeDirectory(localItems, apiItems);

    ref.listen<AsyncValue<List<UserListItem>>>(userListControllerProvider, (previous, next) {
      next.whenData((_) => _schedulePrefetchIfShortList());
    });
    ref.listen(localDirectoryUsersProvider, (previous, next) {
      next.whenData((_) => _schedulePrefetchIfShortList());
    });

    return StreamBuilder<bool>(
      stream: ref.watch(apiClientProvider).reconnectingStream,
      initialData: false,
      builder: (context, reconnectingSnapshot) {
        final reconnecting = reconnectingSnapshot.data ?? false;
        final apiLoading = users.isLoading && apiItems.isEmpty;
        final showInitialLoading = apiLoading && localItems.isEmpty;
        final showBanner = reconnecting || users.hasError;

        return Scaffold(
          backgroundColor: colorScheme.surfaceContainerLowest,
          appBar: AppBar(
            centerTitle: false,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('People', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                Text(
                  'Tap someone to explore movies',
                  style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: () => ref.read(userListControllerProvider.notifier).loadInitial(),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CreateUserScreen(),
              ),
            ),
            icon: const Icon(Icons.person_add_rounded),
            label: const Text('New user'),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReconnectingBanner(
                show: showBanner,
                message: reconnecting ? null : 'Unable to reconnect. Pull to refresh or try again shortly.',
              ),
              Expanded(
                child: showInitialLoading
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 40,
                              height: 40,
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Loading directory…',
                              style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      )
                    : items.isEmpty
                        ? _EmptyState(onRetry: () => ref.read(userListControllerProvider.notifier).loadInitial())
                        : RefreshIndicator(
                            onRefresh: () => ref.read(userListControllerProvider.notifier).loadInitial(),
                            edgeOffset: 8,
                            child: NotificationListener<ScrollNotification>(
                              onNotification: (ScrollNotification n) {
                                if (n.metrics.axis != Axis.vertical) return false;
                                final m = n.metrics;
                                if (m.maxScrollExtent <= 0) return false;
                                if (m.pixels >= m.maxScrollExtent - 280) {
                                  ref.read(userListControllerProvider.notifier).loadMore();
                                }
                                return false;
                              },
                              child: CustomScrollView(
                              controller: _controller,
                              physics: const AlwaysScrollableScrollPhysics(),
                              slivers: [
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                                  sliver: SliverToBoxAdapter(
                                    child: Text(
                                      'Directory',
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ),
                                SliverPadding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  sliver: SliverList(
                                    delegate: SliverChildBuilderDelegate(
                                      (context, index) {
                                        final user = items[index];
                                        return Padding(
                                          padding: const EdgeInsets.only(bottom: 10),
                                          child: _UserCard(
                                            user: user,
                                            onTap: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute<void>(
                                                  builder: (_) => MovieListScreen(
                                                    userLocalId: user.navigationLocalId,
                                                    userRemoteId: user.navigationRemoteId,
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        );
                                      },
                                      childCount: items.length,
                                    ),
                                  ),
                                ),
                                const SliverPadding(
                                  padding: EdgeInsets.only(bottom: 96),
                                  sliver: SliverToBoxAdapter(child: SizedBox.shrink()),
                                ),
                              ],
                            ),
                            ),
                          ),
              ),
              StreamBuilder<List<User>>(
                stream: ref.watch(appDatabaseProvider).watchAllUsers(),
                builder: (context, snapshot) {
                  final pending = (snapshot.data ?? []).where((u) => !u.isSynced).toList();
                  if (pending.isEmpty) return const SizedBox.shrink();

                  return Material(
                    color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(0, 12, 0, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'Pending sync',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 100,
                            child: ListView.separated(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              scrollDirection: Axis.horizontal,
                              itemCount: pending.length,
                              separatorBuilder: (context, index) => const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final user = pending[index];
                                return _LocalProfileChip(
                                  name: user.name,
                                  synced: false,
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => MovieListScreen(
                                          userLocalId: user.id,
                                          userRemoteId: user.remoteId,
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({required this.user, required this.onTap});

  final UserListItem user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.surface,
      elevation: 0,
      shadowColor: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: colorScheme.primaryContainer, width: 2),
                  ),
                  child: ClipOval(
                    child: CachedNetworkImage(
                      imageUrl: user.avatar,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        width: 56,
                        height: 56,
                        color: colorScheme.surfaceContainerHighest,
                        child: Icon(Icons.person_rounded, color: colorScheme.onSurfaceVariant),
                      ),
                      errorWidget: (context, url, error) => Container(
                        width: 56,
                        height: 56,
                        color: colorScheme.surfaceContainerHighest,
                        child: Icon(Icons.broken_image_outlined, color: colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [user.firstName, user.lastName].where((s) => s.isNotEmpty).join(' '),
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user.localDbId != null
                            ? [
                                if (user.jobTitle != null && user.jobTitle!.isNotEmpty) user.jobTitle!,
                                if (user.remoteIdStr != null) 'ReqRes id ${user.remoteIdStr}',
                                'Tap for movies',
                              ].where((s) => s.isNotEmpty).join(' · ')
                            : 'ID ${user.id} · Tap for movies',
                        style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: colorScheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LocalProfileChip extends StatelessWidget {
  const _LocalProfileChip({
    required this.name,
    required this.synced,
    required this.onTap,
  });

  final String name;
  final bool synced;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SizedBox(
      width: 148,
      child: Material(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(Icons.account_circle_rounded, size: 22, color: colorScheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        name,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: synced ? colorScheme.primaryContainer : colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    synced ? 'Synced' : 'Pending',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: synced ? colorScheme.onPrimaryContainer : colorScheme.onTertiaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.people_outline_rounded, size: 56, color: colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              'No people to show',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'Check your connection, then try again. You can also pull to refresh on the list.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
