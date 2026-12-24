import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/kyc/data/kyc_repository.dart';
import 'package:shehnat_investor/features/kyc/domain/kyc_data.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_bloc.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_event.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

import 'kyc_data_test.dart' show draft, evidence, snapshot;

class _Refusing implements KycRepository {
  _Refusing(this.failure);
  final ApiException failure;
  @override
  Future<KycSnapshot> load() async => KycSnapshot(
    snapshot().applications,
    snapshot().countries,
    snapshot().legal,
    const {},
    recovered: evidence.values.toList(),
  );
  @override
  Future<void> submit(String id, Map<String, dynamic> body) async =>
      throw failure;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const copy = InvestorStrings();
  for (final (failure, message, keeps) in [
    (ApiException(422, 'id_expired'), copy.thisIdHasExpired, true),
    (
      ApiException(400, 'invalid_id_expiry_date'),
      copy.enterTheIdExpiryDate,
      true,
    ),
    (
      ApiException(503, 'kyc_workflow_unavailable'),
      copy.submissionCouldNotBeConfirmed,
      false,
    ),
  ]) {
    test('submit refused with ${failure.code}', () async {
      final bloc = KycBloc(_Refusing(failure), isCurrent: () => true);
      addTearDown(bloc.close);
      Future<void> send(KycEvent event) async {
        bloc.add(event);
        await pumpEventQueue();
      }

      await send(const KycLoad());
      for (final item in evidence.values) {
        await send(KycRecover(item.versionId));
      }
      await send(const KycConsentChanged('terms', true));
      await send(const KycConsentChanged('privacy', true));
      await send(KycReviewRequested(draft()));
      expect(bloc.state.review, isNotNull);
      await send(const KycSubmit());

      expect(bloc.state.error, message);
      expect(bloc.state.confirmed, isFalse);
      expect(bloc.state.review, isNull);
      expect(bloc.state.requiresReload, !keeps);
      expect(bloc.state.accepted.length, keeps ? 2 : 0);
      expect(bloc.state.evidence.length, 2);
    });
  }
}
