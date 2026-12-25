import 'package:shehnat_investor/widgets/term_help.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';

import 'dart:async';


import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show
        BlocBuilder,
        BlocConsumer,
        BlocListener,
        ReadContext,
        WatchContext;
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

import 'package:shehnat_investor/features/participation/presentation/investment_outcomes.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_bloc.dart';
import 'package:shehnat_investor/features/participation/domain/investment_projection.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_event.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_state.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';


import 'submission.dart';
import 'data.dart'
    show
        ParticipationContext,
        ListingQuantities;
import 'journey_page.dart';

// Scope the draft to the authenticated session and listing.
class InvestPage extends StatelessWidget {
  const InvestPage({super.key, required this.listingId, this.calculatorDraft});
  final String listingId;
  final InvestmentCalculatorDraft? calculatorDraft;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated ||
        !context.read<AuthBloc>().isCurrentSession(auth.account)) {
      return const SizedBox.shrink();
    }
    final api = context.watch<InvestorApi>();
    final store = context.read<PendingStore>();
    final scope = context.watch<FinancialScope>();
    if (scope.isClosed) return const SizedBox.shrink();
    return _InvestForm(
      key: ValueKey((listingId, scope)),
      scope: scope,
      account: auth.account,
      listingId: listingId,
      api: api,
      store: store,
      calculatorDraft: calculatorDraft,
    );
  }
}

class _InvestForm extends StatefulWidget {
  const _InvestForm({
    super.key,
    required this.listingId,
    required this.api,
    required this.store,
    required this.scope,
    required this.account,
    this.calculatorDraft,
  });
  final String listingId;
  final InvestmentCalculatorDraft? calculatorDraft;
  final InvestorApi api;
  final PendingStore store;
  final FinancialScope scope;
  final SessionAccount account;

  @override
  State<_InvestForm> createState() => _InvestState();
}

class _InvestState extends State<_InvestForm> {
  final _form = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  late final ParticipationBloc _bloc;
  // An amount brought from the calculator goes straight to review, once.
  bool _reviewOnArrival = false;

  @override
  void initState() {
    super.initState();
    // Prefill only. The existing review still verifies current approved terms,
    // available wallet, minimum, capacity, eligibility and risk consent.
    final draft = widget.calculatorDraft;
    if (draft != null &&
        draft.listingId == widget.listingId &&
        RegExp(r'^[1-9][0-9]{0,9}$').hasMatch(draft.amountCents)) {
      _amountController.text = usdEditableAmountFromCents(draft.amountCents);
      _reviewOnArrival = true;
    }
    final auth = context.read<AuthBloc>();
    final access = context.read<AccessBloc>();
    _bloc = ParticipationBloc(
      api: widget.api,
      store: widget.store,
      listingId: widget.listingId,
      canDispatch: () {
        final current = access.state;
        return !access.isClosed &&
            current is AccessReady &&
            current.account.id == widget.account.accountId &&
            current.canInvest;
      },
      sessionIsCurrent: () =>
          mounted &&
          !widget.scope.isClosed &&
          auth.isCurrentSession(widget.account),
    );
  }

  @override
  void dispose() {
    unawaited(_bloc.close());
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>();
    if (widget.scope.isClosed || !auth.isCurrentSession(widget.account)) {
      return const SizedBox.shrink();
    }
    return BlocListener<
      ReadBloc<ParticipationContext>,
      ReadState<ParticipationContext>
    >(
      bloc: widget.scope.participation(widget.listingId),
      listener: (context, state) {
        final current = _bloc.state;
        if (_bloc.isClosed ||
            current.busy ||
            current.pending != null ||
            !current.accepted ||
            current.review == null ||
            current is ParticipationSucceeded) {
          return;
        }
        if (state is ReadReady<ParticipationContext> &&
            state.value.pending == null &&
            current.review != state.value.detail.review) {
          _bloc.add(const RiskAcknowledged(false));
        }
      },
      child: BlocConsumer<ParticipationBloc, ParticipationState>(
        bloc: _bloc,
        listenWhen: (previous, current) => current is ParticipationSucceeded,
        listener: (context, state) {
          if (!widget.scope.isClosed) {
            widget.scope.refreshAfterContribution(widget.listingId);
          }
        },
        builder: _buildState,
      ),
    );
  }

  Widget _buildState(BuildContext c, ParticipationState state) {
    if (widget.scope.isClosed ||
        !c.read<AuthBloc>().isCurrentSession(widget.account)) {
      return const SizedBox.shrink();
    }
    final busy = state.busy;
    final accepted = state.accepted;
    final error = state.error;
    if (state case ParticipationSucceeded(:final receipt)) {
      return JourneyPage(
        id: 'SHP-11',
        illustration: ShehnatArt.portfolio,
        title: InvestorStrings.of(context).contributionConfirmed,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShehnatSectionHeader(
              title: InvestorStrings.of(context).investStepRecorded,
            ),
            sectionGap,
            ShehnatReceiptCard(
              title: InvestorStrings.of(c).confirmedContribution,
              amount: ShehnatDisplayValue(
                InvestorStrings.of(c).fundsCommitted,
                usdFromCents(state.pending!.amountCents),
                numeric: true,
              ),
              status: const ShehnatStatusChip(status: ShehnatStatus.funded),
            ),
            sectionGap,
            if (receipt.replayed) ...[
              const SizedBox(height: 12),
              Text(
                InvestorStrings.of(context).theExistingContributionWasRecovered,
              ),
            ],
            sectionGap,
            sectionGap,
            ShehnatButton(
              label: InvestorStrings.of(context).viewInPortfolio,
              illustration: ShehnatArt.portfolio,
              onPressed: () {
                final review = state.pending?.review;
                // Legacy recoveries do not identify an exact historical
                // version. Do not guess a holding or substitute live terms.
                c.go(
                  review == null
                      ? '/portfolio'
                      : holdingLocation(
                          widget.listingId,
                          versionId: review.listingVersionId,
                        ),
                );
              },
            ),
            const SizedBox(height: 16),
            ShehnatButton(
              label: InvestorStrings.of(context).viewWallet,
              illustration: ShehnatArt.wallet,
              onPressed: () => c.go('/wallet'),
              variant: ShehnatButtonVariant.secondary,
            ),
          ],
        ),
      );
    }
    return PopScope(
      canPop: !busy,
      child: JourneyPage(
        id: 'SHP-11',
        illustration: ShehnatArt.portfolio,
        title: InvestorStrings.of(context).participate,
        refresh: busy
            ? null
            : () {
                widget.scope
                    .participation(widget.listingId)
                    .add(const ReadRequested());
                if (state.reviewAmount != null) {
                  widget.scope
                      .quantities(widget.listingId)
                      .add(const ReadRequested());
                }
              },
        child: InvestorReadView(
          bloc: widget.scope.participation(widget.listingId),
          builder: (data) {
            if (widget.scope.isClosed ||
                !c.read<AuthBloc>().isCurrentSession(widget.account)) {
              return const SizedBox.shrink();
            }
            if (data.account.id != widget.account.accountId ||
                data.detail.listing.id != widget.listingId) {
              return InvestorNotice(
                message: InvestorStrings.of(c)
                    .infoParticipationIdentityUnavailable,
                tone: ShehnatCalloutTone.attention,
              );
            }
            final pending = state.pending ?? data.pending,
                reviewAmount = pending?.amountCents ?? state.reviewAmount;
            // A request being sent is not yet an unresolved one.
            final resolving = pending != null && !busy;
            final access = c.watch<AccessBloc>().state;
            final pinned = pending == null ? state.review : pending.review;
            final termsChanged =
                pending == null &&
                pinned != null &&
                pinned != data.detail.review;
            final ownedAccess =
                access is AccessReady &&
                access.account.id == data.account.id &&
                access.party.id == data.party.id &&
                access.canInvest;
            final canReview =
                ownedAccess &&
                data.eligible &&
                data.validWallet &&
                data.detail.status == 'live' &&
                BigInt.parse(data.detail.remainingCents) > BigInt.zero;
            final currentLimitError = pending == null && reviewAmount != null
                ? validateContribution(
                    reviewAmount,
                    data.wallet.walletBalanceCents,
                    data.detail.remainingCents,
                    data.detail.listing.minimumInvestmentCents,
                  )
                : null;
            if (_reviewOnArrival && reviewAmount == null && canReview) {
              _reviewOnArrival = false;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                // Invalid amounts stay on this step with the reason shown.
                if (mounted && (_form.currentState?.validate() ?? false)) {
                  _bloc.add(
                    AmountReviewed(
                      centsFromUsd(_amountController.text),
                      data.detail.review,
                    ),
                  );
                }
              });
            }
            final showReviewedTerms =
                pinned != null && pinned == data.detail.review;
            final newReviewValid = canReview && currentLimitError == null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ShehnatHeading(data.detail.listing.name),
                sectionGap,
                ShehnatSectionHeader(
                  title: resolving
                      ? InvestorStrings.of(context).investResolveSaved
                      : reviewAmount == null
                      ? InvestorStrings.of(context).investStepAmount
                      : InvestorStrings.of(context).investStepReview,
                ),
                const SizedBox(height: 16),
                if (reviewAmount == null) ...[
                  TermHelp(
                    title: InvestorStrings.of(context).helpParticipationTitle,
                    body: InvestorStrings.of(context).helpParticipationBody,
                  ),
                  ShehnatPanel(
                    child: ShehnatMetricGroup(
                      minimumCellWidth: 136,
                      maxColumns: 2,
                      items: [
                        ShehnatDisplayValue(
                          InvestorStrings.of(context).availableWalletBalance,
                          usdFromCents(data.wallet.walletBalanceCents),
                          numeric: true,
                        ),
                        ShehnatDisplayValue(
                          InvestorStrings.of(context).remainingFunding,
                          usdFromCents(data.detail.remainingCents),
                          numeric: true,
                        ),
                      ],
                    ),
                  ),
                  sectionGap,
                ],
                if (!ownedAccess || !data.eligible)
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).verificationRequired,
                    message: InvestorStrings.of(context)
                        .anActiveApprovedInvestorAccount,
                  ),
                if (!data.validWallet)
                  ShehnatCallout(
                    lead: InvestorStrings().walletUnavailableForParticipation,
                    message: InvestorStrings().refreshToObtainAValid,
                  ),
                if (!data.wallet.financialExecutionEnabled) ...[
                  ShehnatCallout(
                    lead: InvestorStrings.of(context)
                        .participationIsNotAvailableYet,
                    message: InvestorStrings.of(context)
                        .youCanReviewTheOpportunity,
                  ),
                  const SizedBox(height: 16),
                ],
                if (resolving) ...[
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).unconfirmedSubmission,
                    message: InvestorStrings.of(context)
                        .aPreviousRequestMayHave,
                  ),
                  const SizedBox(height: 16),
                ],
                if (reviewAmount == null && error != null)
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).notConfirmed,
                    message: error,
                  ),
                if (reviewAmount == null)
                  Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ShehnatTextField(
                          key: const Key('participation-amount'),
                          label: InvestorStrings.of(context)
                              .participationAmountUsd,
                          controller: _amountController,
                          enabled: canReview && !busy,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          helperText: InvestorStrings.of(context)
                              .minimumUsdYouMayFund(
                                formatCents(
                                  data.detail.listing.minimumInvestmentCents,
                                ),
                              ),
                          validator: (v) {
                            try {
                              return validateContribution(
                                centsFromUsd(v ?? ''),
                                data.wallet.walletBalanceCents,
                                data.detail.remainingCents,
                                data.detail.listing.minimumInvestmentCents,
                              );
                            } on FormatException catch (e) {
                              return e.message;
                            }
                          },
                        ),
                        sectionGap,
                        ShehnatButton(
                          label: InvestorStrings.of(context).reviewContribution,
                          illustration: ShehnatArt.portfolio,
                          onPressed: canReview
                              ? () {
                                  if (_form.currentState!.validate()) {
                                    _bloc.add(
                                      AmountReviewed(
                                        centsFromUsd(_amountController.text),
                                        data.detail.review,
                                      ),
                                    );
                                  }
                                }
                              : null,
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (termsChanged)
                    ShehnatCallout(
                      lead: InvestorStrings.of(context).approvedTermsChanged,
                      message: InvestorStrings.of(context)
                          .editTheAmountAndReview,
                    ),
                  if (resolving)
                    ShehnatCallout(
                      lead: InvestorStrings.of(context).savedRequest,
                      message: pinned == null
                          ? InvestorStrings.of(context)
                                .legacyRequestRecoveryOnlyNo
                          : InvestorStrings.of(context).retryUsesSavedRequest,
                    ),
                  if (pending == null && !newReviewValid)
                    ShehnatCallout(
                      lead:
                          InvestorStrings().currentFundingOrEligibilityChanged,
                      message: currentLimitError ?? 'Refresh and review an eligible opportunity before confirming.',
                    ),
                  InvestorArtPanel(
                    title: InvestorStrings.of(context).reviewYourContribution,
                    illustration: ShehnatArt.documents,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShehnatMetricGroup(
                          minimumCellWidth: 136,
                          maxColumns: 1,
                          items: [
                            ShehnatDisplayValue(
                              pending == null
                                  ? InvestorStrings().infoWalletDebit
                                  : InvestorStrings().infoRequestedWalletDebit,
                              usdFromCents(reviewAmount),
                              numeric: true,
                              total: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (showReviewedTerms) ...[
                          ShehnatMetricGroup(
                            minimumCellWidth: 136,
                            maxColumns: 2,
                            items: [
                              ShehnatDisplayValue(
                                InvestorStrings.of(context).dealAmount,
                                usdFromCents(
                                  data.detail.listing.dealAmountCents,
                                ),
                                numeric: true,
                              ),
                              ShehnatDisplayValue(
                                InvestorStrings.of(context).fundingTarget,
                                usdFromCents(
                                  data.detail.listing.fundingTargetCents,
                                ),
                                numeric: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            InvestorStrings.of(context).shipmentQuantities,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          InvestorReadView(
                            bloc: widget.scope.quantities(widget.listingId),
                            builder: (quantities) =>
                                quantities.versionId ==
                                    data.detail.approvedVersionId
                                ? QuantityLines(quantities)
                                : ShehnatCallout(
                                    message: InvestorStrings.of(context)
                                        .quantitiesDoNotMatchTerms,
                                  ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Investor share · ${data.detail.listing.investorProfitPct}% of net profit allocated across contributions',
                          ),
                          const SizedBox(height: 12),
                          if (data
                              .detail
                              .listing
                              .shareholder
                              .isShareholderListing)
                            ShareholderTerms(data.detail.listing.shareholder),
                          Text(
                            'Financial rules · ${data.detail.ruleCode}, revision ${data.detail.ruleRevision}',
                          ),
                        ] else
                          Text(InvestorStrings().originalTermsAreNotAvailable),
                        const SizedBox(height: 12),
                        Text(
                          InvestorStrings.of(context)
                              .noProjectedPayoutIsPromised,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  InvestmentOutcomes(
                    investorProfitPct: showReviewedTerms
                        ? data.detail.listing.investorProfitPct
                        : null,
                  ),
                  const SizedBox(height: 16),
                  if (busy) ...[
                    InvestorNotice(
                      lead: InvestorStrings.of(context).investProcessing,
                      message: InvestorStrings.of(context)
                          .investProcessingDetail,
                    ),
                    const SizedBox(height: 16),
                  ] else
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        pending == null
                            ? 'I have reviewed the terms and understand that capital is at risk.'
                            : 'I want to resolve the saved request using its original amount and terms.',
                      ),
                      value: accepted && !termsChanged,
                      onChanged: termsChanged
                          ? null
                          : (v) => _bloc.add(RiskAcknowledged(v ?? false)),
                    ),
                  if (error != null) ...[
                    ShehnatCallout(
                      lead: InvestorStrings.of(context).notConfirmed,
                      message: error,
                    ),
                    const SizedBox(height: 16),
                  ],
                  BlocBuilder<
                    ReadBloc<ListingQuantities>,
                    ReadState<ListingQuantities>
                  >(
                    bloc: widget.scope.quantities(widget.listingId),
                    builder: (context, quantities) => ShehnatButton(
                      illustration: ShehnatArt.portfolio,
                      label: busy
                          ? InvestorStrings.of(context).investProcessing
                          : pending == null
                          ? InvestorStrings.of(context).confirmContribution
                          : InvestorStrings.of(context).retrySameContribution,
                      loading: busy,
                      onPressed:
                          !busy &&
                              accepted &&
                              !termsChanged &&
                              // A saved request is recovered on its own terms.
                              // A new one needs the reviewed version's quantities.
                              (pending != null ||
                                  (newReviewValid &&
                                      quantities
                                          is ReadReady<ListingQuantities> &&
                                      quantities.value.versionId ==
                                          data.detail.approvedVersionId)) &&
                              ownedAccess &&
                              data.eligible &&
                              data.wallet.financialExecutionEnabled &&
                              data.validWallet
                          ? () {
                              if (c.read<AccessBloc>().state.canInvest) {
                                _bloc.add(ContributionConfirmed(data));
                              }
                            }
                          : null,
                    ),
                  ),
                  if (pending == null && !busy)
                    TextButton(
                      onPressed: () => _bloc.add(const AmountEditRequested()),
                      child: Text(InvestorStrings.of(context).editAmount),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
