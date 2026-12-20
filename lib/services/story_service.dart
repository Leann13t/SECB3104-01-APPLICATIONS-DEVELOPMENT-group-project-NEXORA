import 'package:supabase_flutter/supabase_flutter.dart';

typedef StoryDraft = ({
  String title,
  String category,
  String description,
  String significance,
});

Future<({String description, String significance})> enhanceStory(
  StoryDraft draft,
) async {
  final response = await Supabase.instance.client.functions
      .invoke(
        'enhance-description',
        body: {
          'title': draft.title,
          'category': draft.category,
          'description': draft.description,
          'significance': draft.significance,
        },
      )
      .timeout(const Duration(seconds: 30));
  final data = response.data;
  if (data is Map &&
      data['description'] is String &&
      data['significance'] is String) {
    final description = (data['description'] as String).trim();
    final significance = (data['significance'] as String).trim();
    if (description.isNotEmpty &&
        draft.significance.isEmpty == significance.isEmpty) {
      return (description: description, significance: significance);
    }
  }
  throw const FormatException('Invalid story suggestion');
}
