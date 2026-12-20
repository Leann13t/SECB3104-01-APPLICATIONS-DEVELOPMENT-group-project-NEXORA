import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nexora/core/models/discovery_model.dart';
import 'package:nexora/viewmodels/discovery_viewmodel.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Discovery place(
    String name,
    String category, {
    String? owner,
    bool approved = true,
  }) => Discovery.fromMap({
    'id': name,
    'title': name,
    'category': category,
    'user_id': owner,
    'location': name,
    'is_approved': approved,
  });

  test('any region can be recommended, with optional images', () async {
    final placeRow = place('Kluang', 'food');
    expect(placeRow.hasCustomImage, isFalse);
    expect(
      placeRow
          .copyWith(imageUrl: 'https://example.org/coffee.jpg')
          .hasCustomImage,
      isTrue,
    );
    final vm = DiscoveryViewModel(
      service: FakeDiscoveryService(
        rows: [
          place('Tokyo', 'heritage'),
          placeRow,
          place('Sibu', 'food'),
          place('Penang', 'food', owner: 'other'),
          place('Pending', 'food', owner: 'other', approved: false),
        ],
      ),
    );
    await vm.load();
    expect(vm.recommendations.first.title, 'Tokyo');
    expect(vm.recentUploads.single.title, 'Penang');
    vm.recordSearch('KLUANG', submitted: true);
    expect(vm.recentSearches.single.title, 'Kluang');
    expect(vm.recommendations.map((d) => d.title), ['Sibu', 'Tokyo']);
    vm.recordSearch('Penang', submitted: true);
    expect(vm.recentSearches.first.title, 'Penang');
    expect(vm.recentUploads, isEmpty);
    vm.dispose();
  });

  test('recent places are stored per account and cleared on logout', () async {
    final service = FakeDiscoveryService(rows: [place('Melaka', 'heritage')]);
    final vm = DiscoveryViewModel(service: service);
    await vm.load(userId: 'one');
    vm.recordSearch('melaka', submitted: true);
    await Future<void>.delayed(Duration.zero);
    vm.clearUser();
    expect(vm.recentSearches, isEmpty);
    await vm.load(userId: 'two');
    expect(vm.recentSearches, isEmpty);
    await vm.load(userId: 'one');
    expect(vm.recentSearches.single.title, 'Melaka');
    vm.dispose();
  });
}
