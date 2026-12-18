import 'package:new_coffee/shared/utils/persistent_catalogue_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A [PersistentCatalogueCache] backed by an in-memory store. Widget tests
/// use it so the real `SharedPreferences` platform channel never blocks a
/// pump. The cache code itself still runs unchanged.
PersistentCatalogueCache memoryCatalogueCache() {
  SharedPreferences.setMockInitialValues(const {});
  return PersistentCatalogueCache(preferences: SharedPreferences.getInstance);
}
