import 'package:cloud_firestore/cloud_firestore.dart';

class AppConfig {
  final String premiumPrice;
  final String premiumBannerUrl;

  AppConfig({
    required this.premiumPrice,
    required this.premiumBannerUrl,
  });

  factory AppConfig.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return AppConfig(
      premiumPrice: data['premiumPrice'] ?? 'N/A',
      premiumBannerUrl: data['premiumBannerUrl'] ?? '',
    );
  }
}
