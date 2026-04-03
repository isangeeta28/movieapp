const reqresApiBase = 'https://reqres.in/api';

const reqresApiKey = 'reqres_4fbfef17884b418ea2b45455a9e34753';
const tmdbApiBase = 'https://api.themoviedb.org/3';
const tmdbImageBase = 'https://image.tmdb.org/t/p/w185';
const tmdbImageBasePosterDetail = 'https://image.tmdb.org/t/p/w780';

const tmdbApiKey = String.fromEnvironment(
  'TMDB_API_KEY',
  defaultValue: '9ffbf909c3baaba37d77cfeaeb7482f0',
);
const omdbApiBase = 'https://www.omdbapi.com/';
const omdbApiKey = String.fromEnvironment('OMDB_API_KEY', defaultValue: '564727fa');
