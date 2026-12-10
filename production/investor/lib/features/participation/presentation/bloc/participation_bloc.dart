import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/submission.dart';

import 'participation_event.dart';
import 'participation_state.dart';

/// One instance per authenticated account and listing.
final class ParticipationBloc
    extends Bloc<ParticipationEvent, ParticipationState> {
  ParticipationBloc({
    required this._api,
    required this._store,
    required this.listingId,
    bool Function()? sessionIsCurrent,
    bool Function()? canDispatch,
  }) : _sessionIsCurrent = sessionIsCurrent ?? _alwaysCurrent, _canDispatch=canDispatch ?? _alwaysCurrent, super(const ParticipationDraft()) {
    on<ParticipationEvent>(_handle);
  }

  final InvestorApi _api;
  final PendingStore _store;
  final String listingId;
  final bool Function() _sessionIsCurrent;
  final bool Function() _canDispatch;
  bool _closing = false;
  static bool _alwaysCurrent() => true;

  @override
  Future<void> close() {
    _closing = true;
    return super.close();
  }

  Future<void> _handle(
    ParticipationEvent event,
    Emitter<ParticipationState> emit,
  ) async {
    final current = state;
    if (_closing || !_sessionIsCurrent() || current.busy ||
        current is ParticipationSucceeded) {
      return;
    }
    switch (event) {
      case AmountReviewed(:final amountCents,:final review):
        if (current.pending != null) return;
        emit(ParticipationDraft(reviewAmount: amountCents,review:review));
      case RiskAcknowledged(:final accepted):
        emit(ParticipationDraft(
          reviewAmount: current.reviewAmount,
          review: current.review,
          pending: current.pending,
          accepted: accepted,
          error: current.error,
        ));
      case AmountEditRequested():
        if (current.pending == null) emit(const ParticipationDraft());
      case ContributionConfirmed(:final context):
        await _confirm(context, current, emit);
    }
  }

  Future<void> _confirm(
    ParticipationContext data,
    ParticipationState current,
    Emitter<ParticipationState> emit,
  ) async {
    if (!_canDispatch() || !current.accepted ||
        !data.eligible ||
        !data.wallet.financialExecutionEnabled ||
        data.wallet.currency != 'USD' ||
        data.detail.listing.id != listingId) {
      return;
    }

    final amount = current.pending?.amountCents ??
        data.pending?.amountCents ?? current.reviewAmount;
    if (amount == null) return;
    final existing = current.pending ?? data.pending;
    if (existing==null && (current.review==null || current.review!=data.detail.review)) {
      emit(const ParticipationDraft(error:'Approved terms changed. Review the contribution again.'));
      return;
    }
    final intent = existing ?? PendingContribution(amountCents: amount, key: newContributionKey(),review:current.review);
    emit(ParticipationSubmitting(reviewAmount: amount, pending: intent));

    var durable = existing != null;
    var dispatched = false;
    var savedBeforeDispatch = false;
    PendingContribution? retained = existing;
    try {
      // Re-read durable intent before creating or dispatching a new one.
      final saved = await _store.read(data.account.id, listingId);
      savedBeforeDispatch = saved != null;
      if (saved != null &&
          (saved.key != intent.key || saved.amountCents != intent.amountCents || saved.review != intent.review)) {
        emit(ParticipationDraft(
          pending: saved,
          reviewAmount: saved.amountCents,
          error: 'An existing contribution must be reviewed before retrying.',
        ));
        return;
      }
      if (existing == null && saved == null) {
        if (data.detail.status != 'live' ||
            !RegExp(r'^[1-9][0-9]{0,9} ||
            validateContribution(amount, data.wallet.walletBalanceCents,
                data.detail.remainingCents,
                data.detail.listing.minimumInvestmentCents) != null) {
          emit(ParticipationDraft(
            reviewAmount: amount,
            error: 'Review the current funding limits before confirming.',
          ));
          return;
        }
      }
      durable = durable || saved != null;
      retained = durable ? intent : null;
      await _store.write(data.account.id, listingId, intent);
      durable = true;
      retained = intent;
      if (emit.isDone || _closing || !_sessionIsCurrent()) return;
      if (!_canDispatch()) {
        emit(ParticipationDraft(reviewAmount:amount,pending:intent,error:'Verification or permissions changed. Refresh access before retrying.'));
        return;
      }
      dispatched = true;
      final receipt = ContributionReceipt.fromJson(await _api.contribute(
        listingId, intent.amountCents, idempotencyKey: intent.key,review:intent.review?.toJson(),
      ));
      if (receipt.contributionId.trim().isEmpty ||
          receipt.journalId.trim().isEmpty) {
        throw const FormatException('Incomplete contribution receipt');
      }
      // Cleanup failure cannot invalidate a confirmed server receipt.
      try {
        await _store.clear(data.account.id, listingId);
      } catch (_) {}
      if (!emit.isDone && !_closing && _sessionIsCurrent()) {
        emit(ParticipationSucceeded(receipt, intent));
      }
    } catch (error) {
      final definitive = existing == null && savedBeforeDispatch == false && dispatched && error is ApiException &&
          const {'funding_rejected','insufficient_funds','investment_review_changed','financial_execution_disabled'}.contains(error.code);
      if (definitive) {
        try {
          await _store.clear(data.account.id, listingId);
          retained = null;
        } catch (_) {}
      }
      if (!emit.isDone && !_closing && _sessionIsCurrent()) {
        emit(ParticipationDraft(
          reviewAmount: amount,
          review: intent.review,
          pending: retained,
          error: participationError(error),
          accepted: false,
        ));
      }
    }
  }
}
).hasMatch(amount) ||
            validateContribution(amount, data.wallet.walletBalanceCents,
                data.detail.remainingCents,
                data.detail.listing.minimumInvestmentCents) != null) {
          emit(ParticipationDraft(
            reviewAmount: amount,
            error: 'Review the current funding limits before confirming.',
          ));
          return;
        }
      }
      durable = durable || saved != null;
      retained = durable ? intent : null;
      await _store.write(data.account.id, listingId, intent);
      durable = true;
      retained = intent;
      if (emit.isDone || _closing || !_sessionIsCurrent()) return;
      if (!_canDispatch()) {
        emit(ParticipationDraft(reviewAmount:amount,pending:intent,error:'Verification or permissions changed. Refresh access before retrying.'));
        return;
      }
      dispatched = true;
      final receipt = ContributionReceipt.fromJson(await _api.contribute(
        listingId, intent.amountCents, idempotencyKey: intent.key,
      ));
      if (receipt.contributionId.trim().isEmpty ||
          receipt.journalId.trim().isEmpty) {
        throw const FormatException('Incomplete contribution receipt');
      }
      // Cleanup failure cannot invalidate a confirmed server receipt.
      try {
        await _store.clear(data.account.id, listingId);
      } catch (_) {}
      if (!emit.isDone && !_closing && _sessionIsCurrent()) {
        emit(ParticipationSucceeded(receipt, intent));
      }
    } catch (error) {
      final definitive = existing == null && savedBeforeDispatch == false && dispatched && error is ApiException &&
          ((error.status >= 400 && error.status < 500 && error.status != 408) ||
              error.code == 'financial_execution_disabled');
      if (definitive) {
        try {
          await _store.clear(data.account.id, listingId);
          retained = null;
        } catch (_) {}
      }
      if (!emit.isDone && !_closing && _sessionIsCurrent()) {
        emit(ParticipationDraft(
          reviewAmount: amount,
          pending: retained,
          error: participationError(error),
          accepted: false,
        ));
      }
    }
  }
}
