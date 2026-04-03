import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config.dart';
import '../../models/models.dart';
import '../../repositories/bookmark_repository.dart';
import '../../network/api_client.dart';
import '../controllers/movie_list_controller.dart';
import '../widgets/reconnecting_banner.dart';
import 'movie_detail_screen.dart';

class MovieListScreen extends ConsumerStatefulWidget {
  const MovieListScreen({super.key, required this.userLocalId, required this.userRemoteId});

  final int userLocalId;
  final String? userRemoteId;

  @override
  ConsumerState<MovieListScreen> createState() => _MovieListScreenState();
}

class _MovieListScreenState extends ConsumerState<MovieListScreen> {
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
    if (m.pixels > m.maxScrollExtent - 280) {
      ref.read(movieListControllerProvider(widget.userLocalId).notifier).loadMore();
    }
  }

  Future<void> _prefetchUntilScrollable() async {
    final notifier = ref.read(movieListControllerProvider(widget.userLocalId).notifier);
    for (var i = 0; i < 16; i++) {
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final movies = ref.watch(movieListControllerProvider(widget.userLocalId));

    ref.listen<AsyncValue<List<MovieItem>>>(movieListControllerProvider(widget.userLocalId), (previous, next) {
      next.whenData((_) => _schedulePrefetchIfShortList());
    });

    return StreamBuilder<bool>(
      stream: ref.watch(apiClientProvider).reconnectingStream,
      initialData: false,
      builder: (context, reconnectingSnapshot) {
        final reconnecting = reconnectingSnapshot.data ?? false;

        return Scaffold(
          backgroundColor: colorScheme.surfaceContainerLowest,
          appBar: AppBar(
            centerTitle: false,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Movies',
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  'Trending today · tap heart to save',
                  style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: () => ref.read(movieListControllerProvider(widget.userLocalId).notifier).loadInitial(),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReconnectingBanner(
                show: reconnecting || movies.hasError,
                message: reconnecting ? null : 'Some movie data could not load. Pull to refresh.',
              ),
              Expanded(
                child: StreamBuilder(
                  stream: ref.watch(bookmarkRepositoryProvider).watchUserBookmarks(widget.userLocalId),
                  builder: (context, snapshot) {
                    final bookmarkIds = (snapshot.data ?? []).map((e) => e.movieId).toSet();
                    final items = movies.asData?.value ?? const <MovieItem>[];
                    final loading = movies.isLoading && items.isEmpty;
                    final empty = !loading && items.isEmpty;

                    if (loading) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 40,
                              height: 40,
                              child: CircularProgressIndicator(strokeWidth: 3, color: colorScheme.primary),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Fetching titles…',
                              style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      );
                    }

                    if (empty) {
                      return _MovieListEmpty(
                        onRetry: () =>
                            ref.read(movieListControllerProvider(widget.userLocalId).notifier).loadInitial(),
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: () =>
                          ref.read(movieListControllerProvider(widget.userLocalId).notifier).loadInitial(),
                      edgeOffset: 8,
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (ScrollNotification n) {
                          if (n.metrics.axis != Axis.vertical) return false;
                          final m = n.metrics;
                          if (m.maxScrollExtent <= 0) return false;
                          if (m.pixels >= m.maxScrollExtent - 280) {
                            ref.read(movieListControllerProvider(widget.userLocalId).notifier).loadMore();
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
                                  'Trending picks',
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
                                    final movie = items[index];
                                    final bookmarked = bookmarkIds.contains(movie.id);
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: _MovieRowCard(
                                        movie: movie,
                                        posterUrl: _posterUrl(movie),
                                        bookmarked: bookmarked,
                                        onBookmark: () => ref.read(bookmarkRepositoryProvider).toggleBookmark(
                                              userLocalId: widget.userLocalId,
                                              userRemoteId: widget.userRemoteId,
                                              movie: movie,
                                            ),
                                        onTap: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) => MovieDetailScreen(
                                                movie: movie,
                                                userLocalId: widget.userLocalId,
                                                userRemoteId: widget.userRemoteId,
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
                            const SliverToBoxAdapter(child: SizedBox(height: 24)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String? _posterUrl(MovieItem movie) {
    if (movie.posterPath == null || movie.posterPath!.isEmpty) return null;
    if (movie.posterPath!.startsWith('http')) return movie.posterPath;
    return '$tmdbImageBase${movie.posterPath}';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class _MovieRowCard extends StatelessWidget {
  const _MovieRowCard({
    required this.movie,
    required this.posterUrl,
    required this.bookmarked,
    required this.onBookmark,
    required this.onTap,
  });

  final MovieItem movie;
  final String? posterUrl;
  final bool bookmarked;
  final VoidCallback onBookmark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.55)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 72,
                    height: 108,
                    child: posterUrl == null
                        ? ColoredBox(
                            color: colorScheme.surfaceContainerHighest,
                            child: Icon(Icons.movie_outlined, color: colorScheme.onSurfaceVariant, size: 36),
                          )
                        : CachedNetworkImage(
                            imageUrl: posterUrl!,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => ColoredBox(
                              color: colorScheme.surfaceContainerHighest,
                              child: Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: colorScheme.primary),
                                ),
                              ),
                            ),
                            errorWidget: (context, url, error) => ColoredBox(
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
                        movie.title,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, height: 1.25),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.calendar_today_outlined, size: 14, color: colorScheme.onSurfaceVariant),
                          const SizedBox(width: 6),
                          Text(
                            movie.releaseDate ?? 'Date TBA',
                            style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                      if ((movie.overview ?? '').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          movie.overview!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Material(
                  color: bookmarked ? colorScheme.errorContainer.withValues(alpha: 0.5) : colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  child: IconButton(
                    tooltip: bookmarked ? 'Remove bookmark' : 'Bookmark',
                    onPressed: onBookmark,
                    icon: Icon(
                      bookmarked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: bookmarked ? colorScheme.error : colorScheme.onSurfaceVariant,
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

class _MovieListEmpty extends StatelessWidget {
  const _MovieListEmpty({required this.onRetry});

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
            Icon(Icons.movie_filter_outlined, size: 56, color: colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              'No movies yet',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'Check your connection or API key, then try again.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
