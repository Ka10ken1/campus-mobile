import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../../../shared/models/user.dart';

final policiesRepositoryProvider = Provider<PoliciesRepository>(
  (ref) => PoliciesRepository(ref.watch(apiClientProvider)),
);

class PoliciesRepository {
  PoliciesRepository(this._client);

  final ApiClient _client;

  /// Records the acceptance and returns the user without those policies pending.
  Future<UserInfo> accept(List<String> policyIds) async {
    final response = await _client.dio.post<Map<String, dynamic>>('/policies/accept', data: {'policyIds': policyIds});

    return UserInfo.fromJson(response.data!);
  }
}
