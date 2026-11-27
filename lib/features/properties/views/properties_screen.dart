import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/widgets/banner_ad_widget.dart';
import '../providers/property_provider.dart';
import 'add_property_screen.dart';
import 'rooms_screen.dart';

class PropertiesScreen extends ConsumerWidget {
  const PropertiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final propertiesAsync = ref.watch(propertiesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Properties'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddPropertyScreen()),
            ),
          ),
        ],
      ),
      body: propertiesAsync.when(
        data: (properties) => properties.isEmpty
            ? const Center(child: Text('No properties added yet.'))
            : ListView.builder(
                itemCount: properties.length,
                itemBuilder: (context, index) {
                  final property = properties[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: ListTile(
                      leading: property.logoUrl != null
                          ? CircleAvatar(backgroundImage: NetworkImage(property.logoUrl!))
                          : const CircleAvatar(child: Icon(Icons.home)),
                      title: Text(property.name),
                      subtitle: Text(property.address),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RoomsScreen(
                            propertyId: property.id,
                            propertyName: property.name,
                          ),
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  );
                },
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
      ),
      bottomNavigationBar: BannerAdWidget(),
    );
  }
}
