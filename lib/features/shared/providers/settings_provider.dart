import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:country_picker/country_picker.dart';

import '../models/app_config_model.dart';
import '../repository/config_repository.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

final configRepositoryProvider = Provider((ref) => ConfigRepository());

final appConfigProvider = StreamProvider<AppConfig>((ref) {
  return ref.read(configRepositoryProvider).watchAppConfig();
});

class SelectedCountryNotifier extends Notifier<Country> {
  static const _key = 'selected_country_code';

  @override
  Country build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final code = prefs.getString(_key) ?? 'IN'; // Default to India
    return Country.parse(code);
  }

  void setCountry(Country country) {
    state = country;
    ref.read(sharedPreferencesProvider).setString(_key, country.countryCode);
  }
}

final selectedCountryProvider = NotifierProvider<SelectedCountryNotifier, Country>(() {
  return SelectedCountryNotifier();
});
