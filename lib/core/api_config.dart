/// The hosted backend. Override with `--dart-define=API_BASE_URL=...`.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://taskmasta-api.onrender.com',
);

/// Shared bearer token for the backend, set with `--dart-define=API_TOKEN=...`.
const apiToken = String.fromEnvironment('API_TOKEN');
