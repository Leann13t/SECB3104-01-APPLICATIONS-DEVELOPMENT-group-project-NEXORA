import 'package:supabase_flutter/supabase_flutter.dart';

/// Turns Supabase/database errors into short messages for the UI.
String friendlyDataError(Object error) {
  if (error is PostgrestException) {
    final code = error.code ?? '';
    final msg = error.message.toLowerCase();
    // Table or column missing: the SQL migration has not been run yet.
    if (code == '42P01' ||
        code == '42703' ||
        code == 'PGRST204' ||
        code == 'PGRST205') {
      return 'The database is not set up yet. Ask your team to run the '
          'LoraGuide SQL migration in Supabase.';
    }
    if (code == '42501' || msg.contains('row-level security')) {
      return 'You do not have permission to do that.';
    }
    if (code == '23505') {
      return 'That already exists.';
    }
    if (code == 'PGRST116') {
      return 'That item no longer exists.';
    }
    return error.message;
  }
  if (error is StorageException) {
    if (error.message.toLowerCase().contains('bucket not found')) {
      return 'Photo storage is not set up yet. Ask your team to run the '
          'LoraGuide SQL migration in Supabase.';
    }
    return 'Photo upload failed: ${error.message}';
  }
  if (error is AuthException) return error.message;
  final text = error.toString();
  if (text.contains('SocketException') ||
      text.contains('Failed host lookup') ||
      text.contains('ClientException') ||
      text.contains('TimeoutException')) {
    return 'Cannot reach the server. Check your internet connection.';
  }
  return 'Something went wrong. Please try again.';
}

const String signInRequiredMessage = 'Please log in to do that.';
