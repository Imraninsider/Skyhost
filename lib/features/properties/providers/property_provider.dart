import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../models/property_model.dart';
import '../models/room_model.dart';
import '../repository/property_repository.dart';
import '../../account/providers/account_provider.dart';

import '../../shared/providers/settings_provider.dart';

final propertyRepositoryProvider = Provider((ref) => PropertyRepository());

final propertiesProvider = StreamProvider<List<Property>>((ref) {
  final accountIdAsync = ref.watch(userAccountIdProvider);
  return accountIdAsync.when(
    data: (accountId) {
      if (accountId == null) return Stream.value([]);
      return ref.read(propertyRepositoryProvider).getProperties(accountId);
    },
    loading: () => Stream.value([]),
    error: (_, __) => Stream.value([]),
  );
});

class SelectedPropertyNotifier extends Notifier<Property?> {
  static const _key = 'selected_property_id';

  @override
  Property? build() {
    final properties = ref.watch(propertiesProvider).value;
    if (properties == null || properties.isEmpty) return null;

    final prefs = ref.watch(sharedPreferencesProvider);
    final savedId = prefs.getString(_key);
    
    if (savedId != null) {
      try {
        return properties.firstWhere((p) => p.id == savedId);
      } catch (_) {
        // ID not found in current properties (maybe deleted or account changed)
      }
    }
    
    return properties.first;
  }

  void setProperty(Property? property) {
    state = property;
    if (property != null) {
      ref.read(sharedPreferencesProvider).setString(_key, property.id);
    } else {
      ref.read(sharedPreferencesProvider).remove(_key);
    }
  }
}

final selectedPropertyProvider = NotifierProvider<SelectedPropertyNotifier, Property?>(() {
  return SelectedPropertyNotifier();
});

final roomsProvider = StreamProvider.family<List<Room>, String>((ref, propertyId) {
  return ref.read(propertyRepositoryProvider).getRooms(propertyId);
});
