import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config.dart';
import '../data/providers.dart';
import '../data/app_database.dart';
import '../models/models.dart';
import '../network/api_client.dart';

final movieRepositoryProvider = Provider<MovieRepository>((ref) {
  return MovieRepository(ref.read(apiClientProvider), ref.read(appDatabaseProvider));
});

class MovieRepository {
  MovieRepository(this._apiClient, this._db);

  final ApiClient _apiClient;
  final AppDatabase _db;

  static const int _pageSize = 20;

  static int? _parseTotalPages(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString());
  }

  static const List<MovieItem> _offlineSeedMovies = [
    MovieItem(
      id: 27205,
      title: 'Inception',
      releaseDate: '2010-07-16',
      posterPath: '/s3TBrRGB1fWV65x7Gk6Wq6xw7wD.jpg',
      overview: 'A thief steals corporate secrets through dream-sharing technology.',
    ),
    MovieItem(
      id: 550,
      title: 'Fight Club',
      releaseDate: '1999-10-15',
      posterPath: '/dj9p7hQ6dV2GxH3b6bKp9uYw9xH.jpg',
      overview: 'An insomniac office worker and a devil-may-care soap maker form an underground fight club.',
    ),
    MovieItem(
      id: 157336,
      title: 'Interstellar',
      releaseDate: '2014-11-07',
      posterPath: '/gEU2QniE6E77NI6lCU6MxlNBvIx.jpg',
      overview: 'A team of explorers travel beyond this galaxy to discover... and save humanity.',
    ),
    MovieItem(
      id: 272,
      title: 'Goodfellas',
      releaseDate: '1990-09-19',
      posterPath: '/w4c4cWfVt4g0rJYyX1lXnC8qXwS.jpg',
      overview: 'The story of a man who rises through the criminal underworld.',
    ),
  ];

  Future<(List<MovieItem>, int?)> fetchMovies(int page) async {
    try {
      if (tmdbApiKey.isNotEmpty) {
        final res = await _apiClient.getWithRetry(
          '$tmdbApiBase/trending/movie/day',
          queryParameters: {'language': 'en-US', 'page': page, 'api_key': tmdbApiKey},
        );
        final list = (res.data['results'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(MovieItem.fromTmdbJson)
            .toList();

        await _db.upsertMovies(list);
        final totalPages = _parseTotalPages(res.data['total_pages']);
        return (list, totalPages);
      }
    } catch (_) {
      
    }

    // OMDB fallback (optional).
    try {
      if (omdbApiKey.isNotEmpty) {
        final res = await _apiClient.getWithRetry(
          omdbApiBase,
          queryParameters: {'s': 'batman', 'page': page, 'apikey': omdbApiKey},
        );
        final items = (res.data['Search'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>()
            .map(MovieItem.fromOmdbJson)
            .toList();

        await _db.upsertMovies(items);
        final total = int.tryParse(res.data['totalResults']?.toString() ?? '0') ?? 0;
        const omdbPerPage = 10;
        return (items, (total / omdbPerPage).ceil());
      }
    } catch (_) {
     
    }

    final cachedCount = await _db.getCachedMoviesCount();
    final cachedTotalPages = cachedCount == 0 ? null : (cachedCount / _pageSize).ceil();

    if (cachedCount > 0) {
      final cachedPage = await _db.getCachedMoviesPage(page: page, pageSize: _pageSize);
      return (cachedPage, cachedTotalPages);
    }

    if (page == 1) {
      await _db.upsertMovies(_offlineSeedMovies);
      return (_offlineSeedMovies, 1);
    }

    return (const <MovieItem>[], cachedTotalPages);
  }

  Future<MovieItem> fetchMovieDetails(int movieId, {required MovieItem fallback}) async {
    try {
      if (tmdbApiKey.isNotEmpty) {
        final res = await _apiClient.getWithRetry(
          '$tmdbApiBase/movie/$movieId',
          queryParameters: {'api_key': tmdbApiKey},
        );
        final detailed = MovieItem.fromTmdbJson(res.data as Map<String, dynamic>);
        await _db.upsertMovies([detailed]);
        return detailed;
      }
    } catch (_) {
    
    }

    final cached = await _db.getCachedMovie(movieId);
    return cached ?? fallback;
  }
}
