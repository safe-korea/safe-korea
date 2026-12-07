// The browser app (PWA) never loads the ads SDK.
export 'ad_setup_stub.dart' if (dart.library.io) 'ad_setup_admob.dart';
