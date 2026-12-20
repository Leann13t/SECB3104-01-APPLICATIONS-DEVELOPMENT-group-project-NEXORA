import 'package:geolocator/geolocator.dart';

import '../services/hunt_location.dart';

import 'package:flutter/foundation.dart';

import '../core/models/creature_model.dart';
import '../services/collection_service.dart';
import 'data_errors.dart';

/// The signed-in user's Hunt collection, shared by the Map, Hunt, Home and
/// Profile screens.
class CollectionViewModel extends ChangeNotifier {
  CollectionViewModel({
    CollectionService? service,
    this.readPosition = HuntLocation.read,
  }) : _service = service ?? CollectionService();

  final Future<Position> Function() readPosition;
  final CollectionService _service;

  String? _userId;
  Map<String, DateTime> _collected = {};
  bool _isLoading = false;
  String? _lastError;

  bool get isSignedIn => _userId != null;
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;
  int get collectedCount => _collected.length;

  bool isCollected(String creatureId) => _collected.containsKey(creatureId);
  DateTime? collectedAt(String creatureId) => _collected[creatureId];

  /// The full creature catalogue with this user's collected state applied.
  List<CulturalCreature> get creatures => CulturalCreature
      .curatedGlobalCreatures
      .map(
        (c) => c.copyWith(
          isCollected: isCollected(c.id),
          collectedAt: collectedAt(c.id),
        ),
      )
      .toList();

  Future<void> load({String? userId}) async {
    _userId = userId;
    if (userId == null) {
      clearUser();
      return;
    }
    _isLoading = true;
    notifyListeners();
    try {
      _collected = await _service.fetchCollected(userId);
      _lastError = null;
    } catch (e) {
      debugPrint('Collection load error: $e');
      _lastError = friendlyDataError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearUser() {
    _userId = null;
    _collected = {};
    notifyListeners();
  }

  /// Returns true when the creature is in the user's collection afterwards.
  Future<bool> collect(CulturalCreature creature) async {
    final userId = _userId;
    if (userId == null) {
      _lastError = signInRequiredMessage;
      notifyListeners();
      return false;
    }
    if (isCollected(creature.id)) return true;
    try {
      final fix = await readPosition();
      if (userId != _userId) return false;
      if (HuntLocation.nearest(fix, isCollected)?.id != creature.id) {
        _lastError =
            'Enable precise GPS and move within 50 m of the Hunt location.';
        notifyListeners();
        return false;
      }
      final at = await _service.collect(userId, creature.id, fix);
      if (userId != _userId) return false;
      _collected = {..._collected, creature.id: at};
      _lastError = null;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Collect error: $e');
      _lastError = friendlyDataError(e);
      notifyListeners();
      return false;
    }
  }
}
