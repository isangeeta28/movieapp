import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config.dart';
import '../../models/models.dart';
import '../../repositories/bookmark_repository.dart';
import '../../repositories/movie_repository.dart';

class MovieDetailScreen extends ConsumerStatefulWidget {
  const MovieDetailScreen({
    super.key,
    required this.movie,
    required this.userLocalId,
    required this.userRemoteId,
  });

  final MovieItem movie;
  final int userLocalId;
  final String? userRemoteId;

  @override
  ConsumerState<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends ConsumerState<MovieDetailScreen> {
  late MovieItem _movie;
  bool _loadingDetails = true;

  @override
  void initState() {
    super.initState();
    _movie = widget.movie;
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    try {
      final repo = ref.read(movieRepositoryProvider);
      final detailed = await repo.fetchMovieDetails(
        widget.movie.id,
        fallback: widget.movie,
      );

      if (!mounted) return;
      setState(() => _movie = detailed);
    } finally {
      if (mounted) {
        setState(() => _loadingDetails = false);
      }
    }
  }


  String? _posterUrl(MovieItem? m) {
    if (m == null || m.posterPath == null || m.posterPath!.isEmpty) return null;
    final path = m.posterPath!;
    if (path.startsWith('http')) {
      if (path.contains('image.tmdb.org/t/p/')) {
        return path.replaceFirstMapped(
          RegExp(r'/t/p/w\d+/'),
          (_) => '/t/p/w780/',
        );
      }
      return path;
    }
    return '$tmdbImageBasePosterDetail$path';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final userId = widget.userLocalId;
    final poster = _posterUrl(_movie);
    final media = MediaQuery.of(context);
    final expandedHeight = media.size.width * 1.12;
    final heroH = expandedHeight.clamp(240.0, 440.0);
    final memW = (media.size.width * media.devicePixelRatio).round();
    final memH = (heroH * media.devicePixelRatio).round();

    return StreamBuilder(
      stream: ref.watch(bookmarkRepositoryProvider).watchUserBookmarks(userId),
      builder: (context, snapshot) {
        final ids = (snapshot.data ?? []).map((e) => e.movieId).toSet();
        final isBookmarked = ids.contains(_movie.id);

        return Scaffold(
          backgroundColor: colorScheme.surfaceContainerLowest,
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: heroH,
                pinned: true,
                stretch: true,
                backgroundColor: colorScheme.surface,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                actions: [
                  IconButton(
                    tooltip: isBookmarked ? 'Remove bookmark' : 'Bookmark',
                    onPressed: () => ref.read(bookmarkRepositoryProvider).toggleBookmark(
                          userLocalId: userId,
                          userRemoteId: widget.userRemoteId,
                          movie: _movie,
                        ),
                    icon: Icon(
                      isBookmarked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: isBookmarked ? colorScheme.error : null,
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  stretchModes: const [StretchMode.zoomBackground],
                  titlePadding: const EdgeInsetsDirectional.only(start: 48, bottom: 14, end: 48),
                  title: Text(
                    _movie.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      shadows: const [
                        Shadow(offset: Offset(0, 1), blurRadius: 4, color: Colors.black54),
                      ],
                    ),
                  ),
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (poster != null)
                        CachedNetworkImage(
                          imageUrl: poster,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          filterQuality: FilterQuality.high,
                          memCacheWidth: memW,
                          memCacheHeight: memH,
                          maxWidthDiskCache: memW * 2,
                          maxHeightDiskCache: memH * 2,
                          placeholder: (context, url) => ColoredBox(color: colorScheme.surfaceContainerHighest),
                          errorWidget: (context, url, error) => ColoredBox(
                            color: colorScheme.surfaceContainerHighest,
                            child: Icon(Icons.movie_outlined, size: 64, color: colorScheme.onSurfaceVariant),
                          ),
                        )
                      else
                        ColoredBox(
                          color: colorScheme.surfaceContainerHighest,
                          child: Icon(Icons.movie_outlined, size: 64, color: colorScheme.onSurfaceVariant),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.15),
                              Colors.black.withValues(alpha: 0.75),
                            ],
                            stops: const [0.35, 0.65, 1],
                          ),
                        ),
                      ),
                      if (_loadingDetails)
                        const Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: LinearProgressIndicator(minHeight: 3),
                        ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Chip(
                          avatar: Icon(Icons.calendar_month_rounded, size: 18, color: colorScheme.primary),
                          label: Text(_movie.releaseDate ?? 'Release TBA'),
                          side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.6)),
                          backgroundColor: colorScheme.surface,
                        ),
                        Chip(
                          avatar: Icon(Icons.tag_rounded, size: 18, color: colorScheme.primary),
                          label: Text('TMDB ${_movie.id}'),
                          side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.6)),
                          backgroundColor: colorScheme.surface,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Synopsis',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Material(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      child: Ink(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.55)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            (_movie.overview != null && _movie.overview!.trim().isNotEmpty)
                                ? _movie.overview!
                                : 'No description available for this title.',
                            style: theme.textTheme.bodyLarge?.copyWith(height: 1.45, color: colorScheme.onSurface),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
          bottomNavigationBar: Material(
            elevation: 3,
            color: colorScheme.surface,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: FilledButton.icon(
                  onPressed: () => ref.read(bookmarkRepositoryProvider).toggleBookmark(
                        userLocalId: userId,
                        userRemoteId: widget.userRemoteId,
                        movie: _movie,
                      ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    backgroundColor: isBookmarked ? colorScheme.secondaryContainer : null,
                    foregroundColor: isBookmarked ? colorScheme.onSecondaryContainer : null,
                  ),
                  icon: Icon(isBookmarked ? Icons.favorite_rounded : Icons.favorite_border_rounded),
                  label: Text(isBookmarked ? 'Saved to your list' : 'Save to your list'),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
