import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_config_model.dart';

class ConfigRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<AppConfig> watchAppConfig() {
    return _firestore
        .collection('config')
        .doc('app_settings')
        .snapshots()
        .map((doc) => AppConfig.fromFirestore(doc));
  }
}
