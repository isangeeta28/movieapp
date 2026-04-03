class UserListItem {
  const UserListItem({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.avatar,
    this.localDbId,
    this.remoteIdStr,
    this.jobTitle,
  });

  final int id;
  final String firstName;
  final String lastName;
  final String avatar;

  final int? localDbId;

  final String? remoteIdStr;

  final String? jobTitle;

  int get navigationLocalId => localDbId ?? id;

  String? get navigationRemoteId => remoteIdStr ?? (localDbId == null ? id.toString() : null);

  factory UserListItem.fromJson(Map<String, dynamic> json) {
    return UserListItem(
      id: json['id'] as int,
      firstName: json['first_name'] as String,
      lastName: json['last_name'] as String,
      avatar: json['avatar'] as String,
    );
  }

  factory UserListItem.fromLocalRow({
    required int localId,
    required String name,
    required String job,
    String? remoteId,
  }) {
    final trimmed = name.trim();
    final parts = trimmed.split(RegExp(r'\s+'));
    final first = parts.isNotEmpty ? parts.first : 'User';
    final last = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    final remoteInt = int.tryParse(remoteId ?? '');
    return UserListItem(
      id: remoteInt ?? localId,
      firstName: first,
      lastName: last,
      avatar: 'https://reqres.in/img/faces/${(localId % 12) + 1}-image.jpg',
      localDbId: localId,
      remoteIdStr: remoteId,
      jobTitle: job,
    );
  }
}

class MovieItem {
  const MovieItem({
    required this.id,
    required this.title,
    required this.releaseDate,
    required this.posterPath,
    required this.overview,
  });

  final int id;
  final String title;
  final String? releaseDate;
  final String? posterPath;
  final String? overview;

  factory MovieItem.fromTmdbJson(Map<String, dynamic> json) {
    return MovieItem(
      id: json['id'] as int,
      title: json['title'] as String? ?? 'Untitled',
      releaseDate: json['release_date'] as String?,
      posterPath: json['poster_path'] as String?,
      overview: json['overview'] as String?,
    );
  }

  factory MovieItem.fromOmdbJson(Map<String, dynamic> json) {
    return MovieItem(
      id: (json['imdbID'] as String).hashCode,
      title: json['Title'] as String? ?? 'Untitled',
      releaseDate: json['Year'] as String?,
      posterPath: json['Poster'] as String?,
      overview: json['Plot'] as String?,
    );
  }
}
