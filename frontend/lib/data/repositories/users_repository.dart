import '../../core/result.dart';
import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../models/paginated.dart';
import '../models/user.dart';

class UsersRepository {
  UsersRepository(this._client);
  final ApiClient _client;

  Future<Result<Paginated<User>>> list({
    String? role,
    String? studyStatus,
    bool? hasAccount,
    String? search,
    int page = 1,
    int size = 20,
  }) async {
    try {
      final data = await _client.get(
        '/users',
        query: {
          if (role != null) 'role': role,
          if (studyStatus != null && studyStatus.isNotEmpty)
            'study_status': studyStatus,
          if (hasAccount != null) 'has_account': '$hasAccount',
          if (search != null && search.isNotEmpty) 'search': search,
          'page': '$page',
          'size': '$size',
        },
      );
      return Ok(
        Paginated.fromJson(data as Map<String, dynamic>, User.fromJson),
      );
    } on ApiException catch (e) {
      return Err(e);
    } catch (e) {
      return Err(ApiException(ApiErrorKind.unknown, e.toString()));
    }
  }

  Future<Result<User>> create({
    required String studentNumber,
    required String email,
    required String name,
    required String password,
    required String role,
    String? department,
    String? course,
    int? year,
  }) async {
    try {
      final data = await _client.post(
        '/users',
        body: {
          'student_number': studentNumber,
          'email': email,
          'name': name,
          'password': password,
          'role': role,
          if (department != null && department.isNotEmpty)
            'department': department,
          if (course != null && course.isNotEmpty) 'course': course,
          if (year != null) 'year': year,
        },
      );
      return Ok(User.fromJson(data as Map<String, dynamic>));
    } on ApiException catch (e) {
      return Err(e);
    } catch (e) {
      return Err(ApiException(ApiErrorKind.unknown, e.toString()));
    }
  }

  Future<Result<User>> quickRegisterStudent({
    required String studentNumber,
    required String name,
    String? email,
    String? department,
    String? course,
    int? year,
  }) async {
    try {
      final data = await _client.post(
        '/users/quick-student',
        body: {
          'student_number': studentNumber,
          'name': name,
          if (email != null && email.isNotEmpty) 'email': email,
          if (department != null && department.isNotEmpty)
            'department': department,
          if (course != null && course.isNotEmpty) 'course': course,
          if (year != null) 'year': year,
          'study_status': 'active',
        },
      );
      return Ok(User.fromJson(data as Map<String, dynamic>));
    } on ApiException catch (e) {
      return Err(e);
    } catch (e) {
      return Err(ApiException(ApiErrorKind.unknown, e.toString()));
    }
  }

  Future<Result<String>> resetTemporaryPassword(String userId) async {
    try {
      final data = await _client.post('/users/$userId/reset-password');
      return Ok((data as Map<String, dynamic>)['temporary_password'] as String);
    } on ApiException catch (e) {
      return Err(e);
    } catch (e) {
      return Err(ApiException(ApiErrorKind.unknown, e.toString()));
    }
  }

  Future<Result<String>> revealTemporaryPassword(String userId) async {
    try {
      final data = await _client.get('/users/$userId/temporary-password');
      return Ok((data as Map<String, dynamic>)['temporary_password'] as String);
    } on ApiException catch (e) {
      return Err(e);
    } catch (e) {
      return Err(ApiException(ApiErrorKind.unknown, e.toString()));
    }
  }

  Future<Result<User>> get(String id) async {
    try {
      final data = await _client.get('/users/$id');
      return Ok(User.fromJson(data as Map<String, dynamic>));
    } on ApiException catch (e) {
      return Err(e);
    } catch (e) {
      return Err(ApiException(ApiErrorKind.unknown, e.toString()));
    }
  }

  Future<Result<User>> update(String id, Map<String, dynamic> body) async {
    try {
      final data = await _client.patch('/users/$id', body: body);
      return Ok(User.fromJson(data as Map<String, dynamic>));
    } on ApiException catch (e) {
      return Err(e);
    } catch (e) {
      return Err(ApiException(ApiErrorKind.unknown, e.toString()));
    }
  }

  Future<Result<void>> sendMessage(
    String userId, {
    required String title,
    required String body,
  }) async {
    try {
      await _client.post(
        '/users/$userId/message',
        body: {'title': title, 'body': body},
      );
      return const Ok(null);
    } on ApiException catch (e) {
      return Err(e);
    } catch (e) {
      return Err(ApiException(ApiErrorKind.unknown, e.toString()));
    }
  }

  Future<Result<User>> block(String id) async {
    try {
      final data = await _client.post('/users/$id/block');
      return Ok(User.fromJson(data as Map<String, dynamic>));
    } on ApiException catch (e) {
      return Err(e);
    } catch (e) {
      return Err(ApiException(ApiErrorKind.unknown, e.toString()));
    }
  }

  Future<Result<User>> unblock(String id) async {
    try {
      final data = await _client.post('/users/$id/unblock');
      return Ok(User.fromJson(data as Map<String, dynamic>));
    } on ApiException catch (e) {
      return Err(e);
    } catch (e) {
      return Err(ApiException(ApiErrorKind.unknown, e.toString()));
    }
  }
}
