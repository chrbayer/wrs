{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}}
  },
  config: {
    // Rare characters would otherwise make browsers load fonts from Google.
    fontFallbackBaseUrl: "assets/fonts/fallback/"
  }
});
