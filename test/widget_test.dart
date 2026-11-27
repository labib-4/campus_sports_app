import 'package:campus_sports_app/models/user_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UserModel serialization and deserialization test', () {
    final user = UserModel(
      uid: 'user123',
      username: 'johndoe',
      name: 'John Doe',
      studentId: '21701001',
      department: 'Computer Science & Engineering',
      emailOrPhone: 'john@example.com',
      phoneNumber: '+8801812345678',
      photoUrl: 'https://example.com/avatar.jpg',
      role: 'user',
      authEmail: 'john+johndoe@example.com',
    );

    final map = user.toMap();
    expect(map['uid'], 'user123');
    expect(map['username'], 'johndoe');
    expect(map['name'], 'John Doe');
    expect(map['studentId'], '21701001');
    expect(map['department'], 'Computer Science & Engineering');
    expect(map['emailOrPhone'], 'john@example.com');
    expect(map['phoneNumber'], '+8801812345678');
    expect(map['photoUrl'], 'https://example.com/avatar.jpg');
    expect(map['authEmail'], 'john+johndoe@example.com');

    final reconstructed = UserModel.fromMap(map);
    expect(reconstructed.uid, user.uid);
    expect(reconstructed.username, user.username);
    expect(reconstructed.name, user.name);
    expect(reconstructed.studentId, user.studentId);
    expect(reconstructed.department, user.department);
    expect(reconstructed.emailOrPhone, user.emailOrPhone);
    expect(reconstructed.phoneNumber, user.phoneNumber);
    expect(reconstructed.photoUrl, user.photoUrl);
    expect(reconstructed.authEmail, user.authEmail);
  });
}
