import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nexora/core/models/discovery_model.dart';
import 'package:nexora/core/widgets/notification_bell.dart';
import 'package:nexora/viewmodels/app_data.dart';
import 'package:nexora/viewmodels/discovery_viewmodel.dart';
import 'package:nexora/viewmodels/contribution_inbox.dart';

import 'fakes.dart';

void main() {
  const draft = Discovery(
    id: '',
    title: 'Market',
    category: CulturalCategory.food,
    location: 'Tokyo',
    description: 'Fresh fish',
  );
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'saved and approved notices persist with read preferences per account',
    () async {
      final service = FakeDiscoveryService();
      final vm = DiscoveryViewModel(service: service);
      await vm.load(userId: 'a');
      final post = (await vm.create(draft))!;
      expect(vm.notices.items.map((e) => e.kind), [
        NoticeKind.approved,
        NoticeKind.submitted,
      ]);
      expect(vm.notices.unreadCount, 2);
      vm.notices.markRead();
      vm.notices.setEnabled(false);
      vm.clearUser();
      expect(vm.notices.items, isEmpty);
      await vm.load(userId: 'b');
      expect(vm.notices.items, isEmpty);
      expect(vm.notices.enabled, isTrue);
      await vm.load(userId: 'a');
      expect(vm.notices.enabled, isFalse);
      expect(vm.notices.unreadCount, 0);
      await vm.update(post, post.copyWith(title: 'New name'));
      expect(vm.notices.unreadCount, 1);
      await vm.delete(post);
      expect(vm.notices.items, isEmpty);
    },
  );
  test(
    'failed save adds nothing, failed review only shows submission until retry',
    () async {
      final service = FakeDiscoveryService();
      final vm = DiscoveryViewModel(service: service);
      await vm.load(userId: 'a');
      service.failWith = Exception('offline');
      await vm.create(draft);
      expect(vm.notices.items, isEmpty);
      service.failWith = null;
      service.reviewer = (_) => throw Exception('timeout');
      final pending = (await vm.create(draft))!;
      expect(vm.notices.items.single.kind, NoticeKind.submitted);
      vm.notices.markRead();
      service.reviewer = (d) => d.copyWith(isApproved: true);
      await vm.review(pending);
      expect(vm.notices.unreadCount, 1);
      await vm.refresh();
      expect(vm.notices.items.length, 2);
    },
  );
  testWidgets('bell opens updates and marks both as read', (tester) async {
    final vm = DiscoveryViewModel(service: FakeDiscoveryService());
    await vm.load(userId: 'a');
    await vm.create(draft);
    await tester.pumpWidget(
      AppScope(
        data: AppData(discoveries: vm),
        child: const MaterialApp(
          home: Scaffold(
            body: Center(
              child: NotificationBell(child: Icon(Icons.notifications)),
            ),
          ),
        ),
      ),
    );
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.notifications));
    await tester.pumpAndSettle();
    expect(find.text('Discovery approved'), findsOneWidget);
    expect(find.text('Submission received'), findsOneWidget);
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(vm.notices.unreadCount, 0);
  });
}
