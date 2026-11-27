class UserModel {
  final String uid;
  final String username;
  final String name;
  final String studentId;
  final String department;
  final String emailOrPhone;
  final String phoneNumber;
  final String? photoUrl;
  final String role; // 'admin' or 'user'
  final String authEmail;

  UserModel({
    required this.uid,
    this.username = '',
    this.name = '',
    required this.studentId,
    required this.department,
    required this.emailOrPhone,
    this.phoneNumber = '',
    this.photoUrl,
    this.role = 'user',
    this.authEmail = '',
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'username': username,
      'name': name,
      'studentId': studentId,
      'department': department,
      'emailOrPhone': emailOrPhone,
      'phoneNumber': phoneNumber,
      if (photoUrl != null) 'photoUrl': photoUrl,
      'role': role,
      'authEmail': authEmail.isNotEmpty ? authEmail : emailOrPhone,
      'updatedAt': DateTime.now(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      username: map['username'] ?? '',
      name: map['name'] ?? '',
      studentId: map['studentId'] ?? '',
      department: map['department'] ?? '',
      emailOrPhone: map['emailOrPhone'] ?? map['email'] ?? '',
      phoneNumber: map['phoneNumber'] ?? map['phone'] ?? '',
      photoUrl: map['photoUrl'] ?? map['profileImageUrl'],
      role: map['role'] ?? 'user',
      authEmail: map['authEmail'] ?? map['emailOrPhone'] ?? map['email'] ?? '',
    );
  }

  UserModel copyWith({
    String? uid,
    String? username,
    String? name,
    String? studentId,
    String? department,
    String? emailOrPhone,
    String? phoneNumber,
    String? photoUrl,
    String? role,
    String? authEmail,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      username: username ?? this.username,
      name: name ?? this.name,
      studentId: studentId ?? this.studentId,
      department: department ?? this.department,
      emailOrPhone: emailOrPhone ?? this.emailOrPhone,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role ?? this.role,
      authEmail: authEmail ?? this.authEmail,
    );
  }
}
