import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/submission.dart';
import 'package:shehnat_investor/participation/contribution_lock.dart';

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
  // One command at a time across routes/scopes in the same Dart isolate.
  // Browser tabs additionally use an origin-scoped exclusive Web Lock.
  static final _activeCommands = <(String,String)>{};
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
        !data.validWallet ||
        data.detail.listing.id != listingId) {
      return;
    }

    final commandScope = (data.account.id, listingId);
    if (!_activeCommands.add(commandScope)) {
      emit(ParticipationDraft(reviewAmount:current.reviewAmount,review:current.review,pending:current.pending,error:'Another contribution request is being resolved. Refresh before retrying.'));
      return;
    }
    try {
      final acquired = await withContributionLock(data.account.id, listingId, () async {
        if (emit.isDone || _closing || !_sessionIsCurrent() || !_canDispatch()) return;
        await _confirmLocked(data,current,emit);
      });
      if (!acquired && !emit.isDone && !_closing && _sessionIsCurrent()) {
        emit(ParticipationDraft(reviewAmount:current.reviewAmount,review:current.review,pending:current.pending,error:'Another tab is resolving this contribution. Refresh before retrying.'));
      }
    } catch (_) {
      if (!emit.isDone && !_closing && _sessionIsCurrent()) {
        emit(ParticipationDraft(reviewAmount:current.reviewAmount,review:current.review,pending:current.pending,error:'Unable to safely lock this contribution. Refresh or use a supported secure browser.'));
      }
    } finally {
      _activeCommands.remove(commandScope);
    }
  }

  bool _matches(PendingContribution? stored, PendingContribution intent) =>
      stored != null && stored.key == intent.key &&
      stored.amountCents == intent.amountCents && stored.review == intent.review;

  Future<PendingContribution?> _clearIfMatching(String accountId, PendingContribution intent) async {
    final saved = await _store.read(accountId, listingId);
    if (_closing || !_sessionIsCurrent() || !_matches(saved, intent)) {
      return saved;
    }
    await _store.clear(accountId, listingId);
    // A successful delete is not proof that the recovery record is absent.
    return _store.read(accountId, listingId);
  }

  Future<void> _confirmLocked(ParticipationContext data, ParticipationState current, Emitter<ParticipationState> emit) async {
    final amount = current.pending?.amountCents ??
        data.pending?.amountCents ?? current.reviewAmount;
    if (amount == null) return;
    final existing = current.pending ?? data.pending;
    if (existing==null && (current.review==null || current.review!=data.detail.review)) {
      emit(ParticipationDraft(error:InvestorStrings().approvedTermsChangedReviewThe));
      return;
    }
    final intent = existing ?? PendingContribution(amountCents: amount, key: newContributionKey(),review:current.review);
    emit(ParticipationSubmitting(reviewAmount: amount, pending: intent));

    var dispatched = false;
    var savedBeforeDispatch = false;
    PendingContribution? retained = existing;
    try {
      // Re-read durable intent before creating or dispatching a new one.
      final saved = await _store.read(data.account.id, listingId);
      savedBeforeDispatch = saved != null;
      if (existing != null && saved == null) {
        emit(const ParticipationDraft(error:'The saved request is no longer present. Refresh before making another contribution.'));
        return;
      }
      if (saved != null && !_matches(saved, intent)) {
        emit(ParticipationDraft(
          pending: saved,
          reviewAmount: saved.amountCents,
          error: InvestorStrings().anExistingContributionMustBe,
        ));
        return;
      }
      if (existing == null && saved == null) {
        // Refresh server-owned constraints inside the command lock before a
        // new durable intent. The server transaction still owns final checks.
        final fresh = await InvestorReadRepository(_api).participation(listingId, _store);
        if (emit.isDone || _closing || !_sessionIsCurrent()) return;
        if (fresh.account.id != data.account.id ||
            fresh.party.id != data.party.id ||
            !_canDispatch() || !fresh.eligible ||
            !fresh.validWallet || !fresh.wallet.financialExecutionEnabled) {
          emit(ParticipationDraft(reviewAmount: amount, review: intent.review,
            error: 'Verification, permissions or funding availability changed. Refresh before confirming.'));
          return;
        }
        if (fresh.pending case final savedDuringRefresh?) {
          emit(ParticipationDraft(reviewAmount: savedDuringRefresh.amountCents,
            review: savedDuringRefresh.review, pending: savedDuringRefresh,
            error: InvestorStrings().anExistingContributionMustBe));
          return;
        }
        if (fresh.detail.review != intent.review) {
          emit(ParticipationDraft(error: InvestorStrings().approvedTermsChangedReviewThe));
          return;
        }
        final limitError = validateContribution(amount, fresh.wallet.walletBalanceCents,
            fresh.detail.remainingCents, fresh.detail.listing.minimumInvestmentCents);
        if (fresh.detail.status != 'live' || limitError != null) {
          emit(ParticipationDraft(reviewAmount: amount, review: intent.review,
            error: limitError ?? 'Funding is no longer open. Refresh before confirming.'));
          return;
        }
      }
      retained = saved;
      if (saved == null) {
        // A successful platform write alone is not proof that the recovery
        // record is available. Keep uncertainty local; never dispatch until
        // a read-back verifies the complete intent under the command lock.
        retained = intent;
        try {
          await _store.write(data.account.id, listingId, intent);
        } catch (_) {
          // A storage write can commit before reporting a failure. Reconcile
          // what is actually saved without dispatching any money command.
          try {
            retained = await _store.read(data.account.id, listingId);
          } catch (_) {
            // Keep the attempted key if storage cannot be read either.
          }
          rethrow;
        }
        final persisted = await _store.read(data.account.id, listingId);
        retained = persisted;
        if (!_matches(persisted, intent)) {
          throw const FormatException('Contribution recovery record could not be verified');
        }
      }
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
      // A response arriving after the route/session has retired was not
      // presented to the investor. Preserve the durable key for recovery.
      if (emit.isDone || _closing || !_sessionIsCurrent()) return;
      // Cleanup failure cannot invalidate a confirmed server receipt.
      try {
        await _clearIfMatching(data.account.id, intent);
      } catch (_) {}
      if (!emit.isDone && !_closing && _sessionIsCurrent()) {
        emit(ParticipationSucceeded(receipt, intent));
      }
    } catch (error) {
      final definitive = existing == null && savedBeforeDispatch == false && dispatched && error is ApiException &&
          const {'funding_rejected','insufficient_funds','investment_review_changed','financial_execution_disabled'}.contains(error.code);
      if (definitive) {
        try {
          retained = await _clearIfMatching(data.account.id, intent);
        } catch (_) {}
      }
      if (!emit.isDone && !_closing && _sessionIsCurrent()) {
        emit(ParticipationDraft(
          reviewAmount: retained?.amountCents ?? amount,
          review: retained == null ? intent.review : retained.review,
          pending: retained,
          error: participationError(error),
          accepted: false,
        ));
      }
    }
  }
}
