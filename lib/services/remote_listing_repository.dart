import '../models/listing.dart';
import '../state/listing_store.dart';
import 'auth_repository.dart';

class RemoteListingRepository
    implements ListingRepository, SingleListingRepository {
  RemoteListingRepository(this.api);
  final BackendApi api;

  @override
  Future<List<Listing>> load() async {
    final data = await api.request('GET', '/listings');
    return (data['listings'] as List)
        .map((item) => Listing.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<void> save(List<Listing> listings) async {
    for (final listing in listings) {
      await saveOne(listing);
    }
  }

  @override
  Future<void> saveOne(Listing listing) async {
    final data = await api.request(
      'PUT',
      '/listings/${Uri.encodeComponent(listing.id)}',
      {'listing': listing.toJson()},
    );
    listing.revision = data['revision'] as int? ?? listing.revision;
    listing.reviewReason = data['reviewReason'] as String? ?? '';
  }
}
