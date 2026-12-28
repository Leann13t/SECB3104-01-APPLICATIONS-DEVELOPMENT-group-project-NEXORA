import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/discovery_model.dart';

enum NoticeKind { submitted, approved, rejected }

class ContributionNotice {
  const ContributionNotice(this.post, this.kind);
  final Discovery post;
  final NoticeKind kind;
  String get key => '${post.id}.${kind.name}';
  DateTime? get date => kind == NoticeKind.submitted
      ? post.createdAt
      : post.updatedAt ?? post.createdAt;
  String get title => switch (kind) {
    NoticeKind.submitted => 'Submission received',
    NoticeKind.approved => 'Discovery approved',
    NoticeKind.rejected => 'Changes requested',
  };
  String get message => switch (kind) {
    NoticeKind.submitted =>
      post.isPending
          ? 'Your post is saved and awaiting review.'
          : 'Your post was submitted successfully.',
    NoticeKind.approved => 'Your discovery is now on the cultural map.',
    NoticeKind.rejected =>
      post.reviewNote ?? 'Edit your post in Profile to submit it again.',
  };
}

// Rebuild from the signed-in user's posts. Only read IDs and preferences
// are persisted locally, never private post content.
class ContributionInbox extends ChangeNotifier {
  String? _user;
  bool get signedIn => _user != null;
  bool _enabled = true;
  bool get enabled => _enabled;
  Set<String> _read = {};
  List<ContributionNotice> _items = const [];
  List<ContributionNotice> get items => _items;
  bool unread(ContributionNotice item) => !_read.contains(item.key);
  int get unreadCount => _items.where(unread).length;
  SharedPreferences? _prefs;
  List<Discovery>? _source;

  Future<void> switchAccount(String? user) async {
    _user = user;
    _items = const [];
    _source = null;
    _read = {};
    _enabled = true;
    _prefs = null;
    notifyListeners();
    if (user == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_user != user) return;
      _prefs = prefs;
      _read = (prefs.getStringList('notices.read.$user') ?? []).toSet();
      _enabled = prefs.getBool('notices.enabled.$user') ?? true;
      notifyListeners();
    } catch (_) {
      // Continue with session-only read state if storage is unavailable.
    }
  }

  void sync(List<Discovery> posts) {
    if (!signedIn || identical(posts, _source)) return;
    _source = posts;
    final next = <ContributionNotice>[];
    for (final post in posts.where((p) => p.userId == _user)) {
      next.add(ContributionNotice(post, NoticeKind.submitted));
      if (!post.isPending) {
        next.add(
          ContributionNotice(
            post,
            post.isApproved ? NoticeKind.approved : NoticeKind.rejected,
          ),
        );
      }
    }
    next.sort((a, b) {
      final order = (b.date?.microsecondsSinceEpoch ?? 0).compareTo(
        a.date?.microsecondsSinceEpoch ?? 0,
      );
      return order != 0 ? order : b.kind.index.compareTo(a.kind.index);
    });
    // Only the current review result is shown. An edit returning to pending
    // should make its next decision unread again, even if approved twice.
    final active = next.map((item) => item.key).toSet();
    final previousCount = _read.length;
    _read.retainAll(active);
    if (_read.length != previousCount && posts.isNotEmpty) {
      _prefs?.setStringList('notices.read.$_user', _read.toList());
    }
    _items = List.unmodifiable(next);
    notifyListeners();
  }

  void markRead([ContributionNotice? item]) {
    if (!signedIn) return;
    _read.addAll(item == null ? items.map((n) => n.key) : [item.key]);
    _prefs?.setStringList('notices.read.$_user', _read.toList());
    notifyListeners();
  }

  void setEnabled(bool enabled) {
    _enabled = enabled;
    if (signedIn) _prefs?.setBool('notices.enabled.$_user', enabled);
    notifyListeners();
  }

  @override
  void dispose() {
    _user = null;
    super.dispose();
  }
}
