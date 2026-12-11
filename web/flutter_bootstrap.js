{{flutter_js}}
{{flutter_build_config}}

// Start the app without Flutter's deprecated service worker: the site never serves one, so asking
// for it only cost every fresh visit a failed request and a wait. The server revalidates the files instead.
_flutter.loader.load();
