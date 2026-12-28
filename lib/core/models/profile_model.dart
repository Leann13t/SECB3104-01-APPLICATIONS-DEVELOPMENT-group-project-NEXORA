/// A row of the Supabase `profiles` table.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.username,
    required this.email,
    this.avatarUrl,
    this.bio,
    this.createdAt,
  });

  final String id;
  final String username;
  final String email;
  final String? avatarUrl;
  final String? bio;
  final DateTime? createdAt;

  bool get hasAvatar => avatarUrl != null && avatarUrl!.trim().isNotEmpty;

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      id: map['id'].toString(),
      username: map['username']?.toString() ?? 'Explorer',
      email: map['email']?.toString() ?? '',
      avatarUrl: map['avatar_url']?.toString(),
      bio: map['bio']?.toString(),
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? ''),
    );
  }

  UserProfile copyWith({String? username, String? avatarUrl, String? bio}) {
    return UserProfile(
      id: id,
      username: username ?? this.username,
      email: email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      bio: bio ?? this.bio,
      createdAt: createdAt,
    );
  }
}
