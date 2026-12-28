import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/models/progress_model.dart';
import 'collection_viewmodel.dart';
import 'discovery_viewmodel.dart';
import 'profile_viewmodel.dart';
import 'trip_chat.dart';

/// App-wide data shared by every screen.
///
/// Owns the three data ViewModels and reloads them whenever the user logs in
/// or out, so each account only ever sees its own profile, posts, bookmarks
/// and creatures.
class AppData {
  AppData({
    DiscoveryViewModel? discoveries,
    CollectionViewModel? collection,
    ProfileViewModel? profile,
  }) : discoveries = discoveries ?? DiscoveryViewModel(),
       collection = collection ?? CollectionViewModel(),
       profile = profile ?? ProfileViewModel() {
    this.discoveries.onApproved = this.collection.refreshAwards;
  }

  final DiscoveryViewModel discoveries;
  final CollectionViewModel collection;
  final ProfileViewModel profile;
  final chat = TripChat();

  StreamSubscription<AuthState>? _authSub;
  String? _loadedUserId;
  bool _started = false;

  /// Everything that affects the Profile progress card.
  Listenable get progressListenable =>
      Listenable.merge([discoveries, collection, profile]);

  ExplorerProgress get progress => ExplorerProgress(
    myDiscoveries: discoveries.mine,
    creaturesCollected: collection.collectedCount,
    savedCount: discoveries.savedIds.length,
  );

  /// Starts listening to login/logout and loads the first data.
  /// Safe to call more than once.
  void start() {
    if (_started) return;
    _started = true;
    try {
      final auth = Supabase.instance.client.auth;
      _onUser(auth.currentUser, force: true);
      _authSub = auth.onAuthStateChange.listen(
        (state) => _onUser(state.session?.user),
        onError: (Object e) => debugPrint('Auth stream note: $e'),
      );
    } catch (e) {
      // Supabase is not initialised (e.g. in widget tests).
      debugPrint('AppData not started: $e');
    }
  }

  /// Reloads everything for the current user (pull-to-refresh).
  Future<void> refresh() async {
    User? user;
    try {
      user = Supabase.instance.client.auth.currentUser;
    } catch (_) {
      user = null;
    }
    await _loadFor(user);
  }

  void _onUser(User? user, {bool force = false}) {
    if (!force && user?.id == _loadedUserId) return;
    _loadFor(user);
  }

  Future<void> _loadFor(User? user) async {
    _loadedUserId = user?.id;
    chat.setOwner(user?.isAnonymous == true ? null : user?.id);
    if (user == null) {
      discoveries.clearUser();
      collection.clearUser();
      profile.clear();
    }
    await Future.wait([
      discoveries.load(userId: user?.id),
      collection.load(userId: user?.id),
      profile.load(user),
    ]);
  }

  void dispose() {
    _authSub?.cancel();
    discoveries.dispose();
    collection.dispose();
    profile.dispose();
    chat.dispose();
  }
}

/// Gives a screen's [State] access to the shared [AppData] as `appData`, and
/// rebuilds the screen whenever its discoveries, collection or profile change.
mixin AppDataListener<T extends StatefulWidget> on State<T> {
  AppData? _appData;

  AppData get appData => _appData ?? AppScope.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = AppScope.of(context);
    if (identical(next, _appData)) return;
    _appData?.progressListenable.removeListener(_onAppDataChanged);
    _appData = next;
    next.progressListenable.addListener(_onAppDataChanged);
  }

  void _onAppDataChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _appData?.progressListenable.removeListener(_onAppDataChanged);
    super.dispose();
  }
}

/// Makes the shared [AppData] available to every screen and route.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.data, required super.child});

  final AppData data;

  /// Used when a screen is shown without an [AppScope] above it (e.g. in a
  /// widget test). It never loads from Supabase.
  static final AppData _standalone = AppData();

  static AppData of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    return scope?.data ?? _standalone;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => data != oldWidget.data;
}
