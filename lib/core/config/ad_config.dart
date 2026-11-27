import 'dart:io';

class AdConfig {
  static const bool showAds = true;

  static String get bannerAdUnitId {
    if (Platform.isAndroid) {
      return 'ca-app-pub-3940256099942544/6300978111'; // Android test ID
    } else if (Platform.isIOS) {
      return 'ca-app-pub-3940256099942544/2934735716'; // iOS test ID
    } else {
      throw UnsupportedError('Unsupported platform');
    }
  }
}
