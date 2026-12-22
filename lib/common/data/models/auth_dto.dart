import '../../domain/models/user_role.dart';

/// Auth tokens DTO from API.
class AuthTokensDto {
  const AuthTokensDto({
    required this.accessToken,
    required this.refreshToken,
    this.mustChangePassword = false,
    this.user,
    this.isNewUser = false,
  });

  final String accessToken;
  final String refreshToken;
  final bool mustChangePassword;
  final UserDto? user;

  /// `POST /auth/otp/verify` only: the account was created by this sign-in.
  final bool isNewUser;

  factory AuthTokensDto.fromJson(Map<String, dynamic> json) => AuthTokensDto(
        accessToken: json['access_token'] as String? ?? json['accessToken'] as String? ?? '',
        refreshToken: json['refresh_token'] as String? ?? json['refreshToken'] as String? ?? '',
        mustChangePassword: json['must_change_password'] as bool? ?? json['mustChangePassword'] as bool? ?? false,
        user: json['user'] != null ? UserDto.fromJson(json['user']) : null,
        isNewUser: json['is_new_user'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'must_change_password': mustChangePassword,
        if (user != null) 'user': user!.toJson(),
      };
}

/// User profile DTO from API.
class UserDto {
  const UserDto({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final UserRole role;
  final String? avatarUrl;

  factory UserDto.fromJson(Map<String, dynamic> json) => UserDto(
        id: json['id']?.toString() ?? '',
        // Registration responses (and possibly login, for accounts created
        // via self-registration) key the display name as `full_name` rather
        // than `name` — fall back to it so those users don't cache with an
        // empty name.
        // A new OTP sign-up has `full_name: ""` (staff) or `customerName: null`
        // (client) until the profile wizard is done.
        name: json['name'] as String? ??
            json['full_name'] as String? ??
            json['customerName'] as String? ??
            '',
        email: json['email'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        role: UserRole.fromString(json['role'] as String?),
        avatarUrl: json['avatar_url'] as String? ?? json['avatarUrl'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'role': role.value,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
      };
}

/// App version check DTO.
class AppVersionDto {
  const AppVersionDto({
    required this.minimumVersionCode,
    required this.latestVersionCode,
    required this.forceUpdate,
    this.updateUrl,
    this.message,
    this.features = const <String, bool>{},
  });

  final int minimumVersionCode;
  final int latestVersionCode;
  final bool forceUpdate;
  final String? updateUrl;
  final String? message;
  final Map<String, bool> features;

  factory AppVersionDto.fromJson(Map<String, dynamic> json) => AppVersionDto(
        minimumVersionCode: json['minimum_version_code'] as int? ??
            json['minimumVersionCode'] as int? ??
            1,
        latestVersionCode: json['latest_version_code'] as int? ??
            json['latestVersionCode'] as int? ??
            1,
        forceUpdate: json['force_update'] as bool? ?? json['forceUpdate'] as bool? ?? false,
        updateUrl: json['update_url'] as String? ?? json['updateUrl'] as String?,
        message: json['message'] as String?,
        features: {
          if (json['features'] is Map)
            for (final e in (json['features'] as Map).entries)
              if (e.key is String) e.key as String: e.value == true,
        },
      );
}
