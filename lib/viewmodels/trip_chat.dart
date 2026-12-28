import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef ChatTurn = ({String role, String text});

Future<String> _ask(List<ChatTurn> history) async {
  final response = await Supabase.instance.client.functions
      .invoke(
        'trip-chat',
        body: {
          'messages': [
            for (final m in history) {'role': m.role, 'text': m.text},
          ],
        },
      )
      .timeout(const Duration(seconds: 50));
  final text = response.data['text'] as String;
  if (text.trim().isEmpty) throw const FormatException();
  return text;
}

class TripChat extends ChangeNotifier {
  TripChat({this.ask = _ask});
  final Future<String> Function(List<ChatTurn>) ask;
  final _messages = <ChatTurn>[];
  List<ChatTurn> get messages => List.unmodifiable(_messages);
  String? _owner;
  bool get signedIn => _owner != null;
  bool busy = false;
  String? error;
  String? failed;
  int _generation = 0;

  void setOwner(String? id) {
    if (id == _owner) return;
    _owner = id;
    clear();
  }

  void clear() {
    _generation++;
    _messages.clear();
    busy = false;
    error = failed = null;
    notifyListeners();
  }

  Future<void> send(String value) async {
    final text = value.trim();
    if (!signedIn || busy || text.isEmpty || text.length > 1500) return;
    final generation = _generation;
    busy = true;
    error = failed = null;
    _messages.add((role: 'user', text: text));
    notifyListeners();
    try {
      final reply = await ask(
        _messages.sublist(_messages.length > 9 ? _messages.length - 9 : 0),
      );
      if (_generation != generation) return;
      _messages.add((role: 'model', text: reply));
      if (_messages.length > 80) _messages.removeRange(0, 2);
    } catch (e) {
      if (_generation != generation) return;
      failed = _messages.removeLast().text;
      error = switch (e is FunctionException ? e.status : null) {
        401 => 'Please sign in again.',
        422 => 'I couldn’t answer that. Try rephrasing your question.',
        429 => 'Chat is busy. Please try again later.',
        _ => 'I couldn’t connect. Try again in a moment.',
      };
    } finally {
      if (_generation == generation) {
        busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}
