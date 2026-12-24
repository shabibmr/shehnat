import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/json_read.dart';
import 'package:shehnat_investor/participation/submission.dart';

import '../data/top_up_history.dart';

/// A transfer reference or a proof receipt. Neither is a wallet credit.
class FundingReceipt {
  FundingReceipt.fromJson(Map<String, dynamic> json)
    : id = reqString(json, 'id'),
      status = reqString(json, 'status'),
      amountCents = reqCents(json, 'amountCents'),
      paymentReference = reqString(json, 'paymentReference'),
      replayed = reqBool(json, 'replayed') {
    if (!const {'awaiting_proof', 'awaiting_review'}.contains(status) ||
        !RegExp(r'^SN[0-9A-F]{16}$').hasMatch(paymentReference) ||
        json.containsKey('credit_journal_id') ||
        json.containsKey('ledgerTransactionId') ||
        json.containsKey('journalId')) {
      throw const FormatException(
        'A transfer request cannot credit the wallet',
      );
    }
  }

  final String id, status, amountCents, paymentReference;
  final bool replayed;
}

class TopUpState {
  const TopUpState({
    this.busy = false,
    this.submissionUnconfirmed = false,
    this.receipt,
    this.message,
  });

  final bool busy, submissionUnconfirmed;
  final FundingReceipt? receipt;
  final String? message;
}

class TopUpCubit extends Cubit<TopUpState> {
  TopUpCubit(this._api) : super(const TopUpState());

  final InvestorApi _api;
  String? _key, _cents, _proofId;
  Set<String> _seen = const {}, _before = const {};
  bool _working = false;

  /// Settles local state against the server's own history. A request that is
  /// recorded and closed releases its receipt, message and idempotency key. A
  /// lost request that is not listed keeps the key, so a retry cannot create a
  /// second one.
  void reconcile(TopUpHistory history) {
    if (_working || isClosed) return;
    _seen = {for (final item in history.items) item.id};
    final tracked =
        state.receipt?.id ??
        _proofId ??
        (_key == null
            ? null
            : history.items
                  .where(
                    (item) =>
                        !_before.contains(item.id) && item.amountCents == _cents,
                  )
                  .firstOrNull
                  ?.id);
    final recorded = history.items.where((item) => item.id == tracked);
    if (recorded.isNotEmpty && !recorded.first.isOpen) {
      _key = _cents = _proofId = null;
      emit(const TopUpState());
    } else if (state.submissionUnconfirmed) {
      emit(TopUpState(receipt: state.receipt));
    }
  }

  Future<void> requestReference(String dollars) async {
    if (_working ||
        state.busy ||
        state.submissionUnconfirmed ||
        state.receipt != null) {
      return;
    }
    late final String cents;
    try {
      cents = centsFromUsd(dollars);
    } on FormatException catch (error) {
      emit(TopUpState(message: error.message));
      return;
    }
    if (!RegExp(r'^[1-9][0-9]{0,11}$').hasMatch(cents)) {
      emit(
        TopUpState(
          message: InvestorStrings().enterAUsdAmountWithin,
        ),
      );
      return;
    }
    _key ??= newContributionKey();
    _cents = cents;
    _before = _seen;
    _proofId = null;
    _working = true;
    var dispatched = false;
    emit(const TopUpState(busy: true));
    try {
      dispatched = true;
      final body = await _api.createFundingRequest(
        amountCents: cents,
        idempotencyKey: _key!,
      );
      final receipt = FundingReceipt.fromJson(body);
      if (receipt.amountCents != cents) {
        throw const FormatException('Unexpected funding receipt');
      }
      if (!isClosed) emit(TopUpState(receipt: receipt));
    } catch (error) {
      if (!isClosed) _fail(error, dispatched, creating: true);
    } finally {
      _working = false;
    }
  }

  Future<void> uploadProof({
    required String requestId,
    required String filename,
    required String mimeType,
    required List<int> bytes,
  }) async {
    if (_working || state.busy || state.submissionUnconfirmed) return;
    final name = filename.replaceAll(RegExp(r'[\\/\x00-\x1f]'), '_').trim();
    final kept = state.receipt;
    if (!const {
          'application/pdf',
          'image/jpeg',
          'image/png',
        }.contains(mimeType) ||
        name.isEmpty ||
        name.length > 200 ||
        bytes.isEmpty ||
        bytes.length > 5 * 1024 * 1024) {
      emit(
        TopUpState(
          receipt: kept,
          message: InvestorStrings().chooseAPdfJpegOr,
        ),
      );
      return;
    }
    _proofId = requestId;
    _working = true;
    var dispatched = false;
    emit(TopUpState(busy: true, receipt: kept));
    try {
      dispatched = true;
      final body = await _api.uploadFundingProof(
        id: requestId,
        filename: name,
        mimeType: mimeType,
        bytes: bytes,
      );
      if (reqString(body, 'id') != requestId ||
          reqString(body, 'status') != 'awaiting_review' ||
          reqBool(body, 'replayed') ||
          body.containsKey('credit_journal_id') ||
          body.containsKey('ledgerTransactionId') ||
          body.containsKey('journalId')) {
        throw const FormatException('Uploading proof cannot credit the wallet');
      }
      if (!isClosed) {
        emit(
          TopUpState(
            receipt: kept,
            message: InvestorStrings().proofReceivedNoCredit,
          ),
        );
      }
    } catch (error) {
      if (!isClosed) _fail(error, dispatched, creating: false, receipt: kept);
    } finally {
      _working = false;
    }
  }

  void _fail(
    Object error,
    bool dispatched, {
    required bool creating,
    FundingReceipt? receipt,
  }) {
    final refused =
        error is ApiException &&
        (error.status == 503 || (error.status >= 400 && error.status < 500));
    if (dispatched && !refused) {
      emit(
        TopUpState(
          receipt: receipt,
          submissionUnconfirmed: true,
          message: creating
              ? const InvestorStrings().theTransferReferenceWasNot
              : const InvestorStrings().theProofWasNotConfirmed,
        ),
      );
      return;
    }
    if (creating) _key = null;
    emit(
      TopUpState(
        receipt: receipt,
        message: _message(error, creating: creating) + safeSupportReference(error),
      ),
    );
  }

  String _message(Object error, {required bool creating}) {
    if (error is ApiException) {
      return switch (error.code) {
        'instructions_unavailable' =>
          const InvestorStrings().transferInstructionsAreNotAvailable,
        'financial_execution_disabled' => const InvestorStrings().bankTransfersAreNotAvailable,
        'party_not_eligible' ||
        'party_restricted' ||
        'bank_country_restricted' =>
          const InvestorStrings().thisAccountCannotRequestA,
        'proof_already_uploaded' =>
          const InvestorStrings().proofIsAlreadyWithStaff,
        'funding_request_closed' =>
          const InvestorStrings().thisRequestIsAlreadyWith,
        'stale_funding_request' => const InvestorStrings().thisRequestDoesNotMatch,
        _ =>
          creating
              ? const InvestorStrings().transferReferenceNotCreated
              : const InvestorStrings().theProofWasNotAccepted,
      };
    }
    return creating
        ? const InvestorStrings().transferReferenceNotCreated
        : const InvestorStrings().theProofWasNotAccepted;
  }
}
