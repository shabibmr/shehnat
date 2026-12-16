import 'package:shehnat_investor/api/support_reference.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/json_read.dart';
import 'package:shehnat_investor/participation/submission.dart';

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
  String? _key;
  bool _working = false;

  void acknowledgeRefresh() {
    if (state.submissionUnconfirmed && !isClosed) emit(const TopUpState());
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
        const TopUpState(
          message: 'Enter a USD amount within the supported limit.',
        ),
      );
      return;
    }
    _key ??= newContributionKey();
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
          message: 'Choose a PDF, JPEG or PNG file up to 5 MiB.',
        ),
      );
      return;
    }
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
            message: 'Proof received. It does not credit the wallet. Staff still have to record it, and a different person has to approve it.',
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
              ? 'The transfer reference was not confirmed. Refresh history before trying again.'
              : 'The proof was not confirmed. Refresh history before uploading again.',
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
          'Transfer instructions are not available. Do not send money.',
        'financial_execution_disabled' => 'Bank transfers are not available.',
        'party_not_eligible' ||
        'party_restricted' ||
        'bank_country_restricted' =>
          'This account cannot request a transfer right now.',
        'proof_already_uploaded' =>
          'Proof is already with staff. Refresh history.',
        'funding_request_closed' =>
          'This request is already with staff. Refresh history.',
        'stale_funding_request' => 'This request does not match the earlier amount. Refresh history before trying again.',
        _ =>
          creating
              ? 'The transfer reference was not created. Check the amount and try again.'
              : 'The proof was not accepted. Check the file and try again.',
      };
    }
    return creating
        ? 'The transfer reference was not created. Check the amount and try again.'
        : 'The proof was not accepted. Check the file and try again.';
  }
}
