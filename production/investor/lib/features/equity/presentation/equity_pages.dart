import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show
        BlocProvider,
        BlocBuilder,
        BlocListener,
        ReadContext,
        WatchContext,
        Cubit;
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';

import '../data/equity_capital.dart';
import '../data/equity_history_selection.dart';
import '../data/equity_statement.dart';
import 'equity_history_panel.dart';

class EquityPage extends StatelessWidget {
  const EquityPage({super.key});
  @override
  Widget build(BuildContext context) {
    final strings = InvestorStrings.of(context);
    final auth = context.watch<AuthBloc>();
    final session = auth.state;
    if (session is! AuthAuthenticated ||
        !auth.isCurrentSession(session.account) ||
        !context.watch<AccessBloc>().state.canAccessEquity) {
      return ScaffoldPage(
        screenId: 'EQ-01',
        illustration: ShehnatArt.portfolio,
        title: strings.equityTitle,
        purpose: strings.equityAccessRequired,
      );
    }
    final api = context.watch<InvestorApi>();
    return BlocProvider<ReadBloc<EquityAccess>>(
      key: ObjectKey(api),
      create: (_) => ReadBloc<EquityAccess>(
        () async => EquityAccess.fromJson(await api.equity()),
      )..add(const ReadRequested()),
      child: BlocListener<ReadBloc<EquityAccess>, ReadState<EquityAccess>>(
        listener: (context, state) {
          if (state is ReadFailed<EquityAccess> &&
              state.error is ApiException &&
              (state.error as ApiException).status == 403) {
            context.read<AccessBloc>().add(const AccessRefreshRequested());
          }
        },
        child: BlocBuilder<ReadBloc<EquityAccess>, ReadState<EquityAccess>>(
          builder: (context, state) => ScaffoldPage(
            screenId: 'EQ-01',
            illustration: ShehnatArt.portfolio,
            title: strings.equityTitle,
            purpose: strings.equityAccountPurpose,
            layout: InvestorPageLayout.detail,
            children: [
              if (state is ReadLoading<EquityAccess>) const InvestorLoading(),
              if (state is ReadFailed<EquityAccess>)
                InvestorNotice(
                  message: strings.equityAccessFailed,
                  tone: ShehnatCalloutTone.error,
                ),
              if (state is ReadReady<EquityAccess> && state.value.eligible) ...[
                _DashboardSummary(
                  api: api,
                  auth: auth,
                  session: session,
                  access: context.read<AccessBloc>(),
                ),
                ScreenButton(
                  label: strings.equityCapitalBalance,
                  illustration: ShehnatArt.bank,
                  onPressed: () => context.push('/profile/equity/capital'),
                ),
                ScreenButton(
                  label: strings.equityPostedDistributions,
                  illustration: ShehnatArt.documents,
                  onPressed: () => context.push('/profile/equity/treasury'),
                ),
              ],
              ScreenButton(
                label: strings.equityRefreshAccess,
                onPressed: () => context.read<ReadBloc<EquityAccess>>().add(
                  const ReadRequested(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatementState {
  const _StatementState({this.value, this.busy = false, this.error});
  final EquityStatement? value;
  final bool busy;
  final String? error;
}

class _StatementCubit extends Cubit<_StatementState> {
  _StatementCubit(this.api, this.current, this.onForbidden)
    : super(const _StatementState(busy: true));
  final InvestorApi api;
  final bool Function() current;
  final void Function() onForbidden;
  int _generation = 0;
  bool _retired = false;
  @override
  Future<void> close() {
    _retired = true;
    _generation++;
    return super.close();
  }

  Future<void> load({bool more = false}) async {
    if (_retired || !current() || isClosed) return;
    final prior = state.value;
    if (more && (state.busy || prior?.nextCursor == null)) return;
    final gen = ++_generation;
    emit(_StatementState(value: more ? prior : null, busy: true));
    try {
      final page = EquityStatement.fromJson(
        await api.equityStatement(before: more ? prior!.nextCursor : null),
      );
      if (!_retired && !isClosed && current() && gen == _generation) {
        emit(_StatementState(value: more ? prior!.append(page) : page));
      }
    } catch (error) {
      if (!_retired && !isClosed && current() && gen == _generation) {
        // Fail closed after any failed request; no stale protected data retained.
        emit(const _StatementState(error: 'statement_unavailable'));
        if (error is ApiException && error.status == 403) onForbidden();
      }
    }
  }
}

class TreasuryProfitPage extends StatelessWidget {
  const TreasuryProfitPage({super.key});
  @override
  Widget build(BuildContext context) {
    final strings = InvestorStrings.of(context);
    final access = context.watch<AccessBloc>();
    final auth = context.watch<AuthBloc>();
    final session = auth.state;
    if (!access.state.canAccessEquity ||
        session is! AuthAuthenticated ||
        !auth.isCurrentSession(session.account)) {
      return ScaffoldPage(
        screenId: 'EQ-07',
        illustration: ShehnatArt.documents,
        title: strings.equityTreasuryTitle,
        purpose: strings.equityAccessRequired,
      );
    }
    final api = context.watch<InvestorApi>();
    return BlocProvider<_StatementCubit>(
      key: ObjectKey(api),
      create: (_) => _StatementCubit(
        api,
        () =>
            auth.isCurrentSession(session.account) &&
            !access.isClosed &&
            access.state.canAccessEquity,
        () => access.add(const AccessRefreshRequested()),
      )..load(),
      child: BlocBuilder<_StatementCubit, _StatementState>(
        builder: (context, state) => ScaffoldPage(
          screenId: 'EQ-07',
          illustration: ShehnatArt.documents,
          title: strings.equityTreasuryTitle,
          purpose: strings.equityTreasuryPurpose,
          layout: InvestorPageLayout.detail,
          children: [
            if (state.busy) const InvestorLoading(),
            if (state.error != null)
              InvestorNotice(
                message: strings.equityStatementFailed,
                tone: ShehnatCalloutTone.error,
              ),
            if (state.value != null) ...[
              if (state.value!.items.isEmpty)
                ShehnatEmptyState(
                  title: strings.equityNoDistributions,
                  illustration: ShehnatArt.documents,
                ),
              EquityHistoryPanel(statement: state.value!),
              if (state.value!.nextCursor != null)
                ScreenButton(
                  label: strings.equityHistoryLoadMore,
                  onPressed: state.busy
                      ? null
                      : () => context.read<_StatementCubit>().load(more: true),
                ),
            ],
            ScreenButton(
              label: strings.equityRefreshStatement,
              onPressed: state.busy
                  ? null
                  : () => context.read<_StatementCubit>().load(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Summary of the first page of own posted distributions. Counts and totals
/// cover loaded rows only and are never presented as a capital balance.
class _DashboardSummary extends StatelessWidget {
  const _DashboardSummary({
    required this.api,
    required this.auth,
    required this.session,
    required this.access,
  });
  final InvestorApi api;
  final AuthBloc auth;
  final AuthAuthenticated session;
  final AccessBloc access;
  @override
  Widget build(BuildContext context) {
    final strings = InvestorStrings.of(context);
    return BlocProvider<_StatementCubit>(
      key: ObjectKey(api),
      create: (_) => _StatementCubit(
        api,
        () =>
            auth.isCurrentSession(session.account) &&
            !access.isClosed &&
            access.state.canAccessEquity,
        () => access.add(const AccessRefreshRequested()),
      )..load(),
      child: BlocBuilder<_StatementCubit, _StatementState>(
        builder: (context, state) {
          final value = state.value;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (state.busy) const LinearProgressIndicator(),
              if (state.error != null)
                InvestorNotice(
                  message: strings.equityStatementFailed,
                  tone: ShehnatCalloutTone.error,
                ),
              if (value != null) ...[
                if (value.items.isEmpty)
                  ShehnatEmptyState(
                    title: strings.equityNoDistributions,
                    illustration: ShehnatArt.documents,
                  )
                else ...[
                  ShehnatSummaryCard(
                    title: strings.equityPostedDistributions,
                    primary: ShehnatDisplayValue(
                      strings.infoLoadedPostedAmount,
                      usdFromCents(EquityHistorySelection(value).totalCents),
                      numeric: true,
                    ),
                    metrics: [
                      ShehnatDisplayValue(
                        strings.infoLoadedDistributionCount,
                        '${value.items.length}${value.nextCursor != null ? '+' : ''}',
                        numeric: true,
                      ),
                    ],
                    metadata: [
                      if (value.nextCursor != null)
                        strings.equityDashboardPartial,
                    ],
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _CapitalState {
  const _CapitalState({this.value, this.busy = false, this.error});
  final EquityCapital? value;
  final bool busy;
  final String? error;
}

class _CapitalCubit extends Cubit<_CapitalState> {
  _CapitalCubit(this.api, this.current, this.onForbidden)
    : super(const _CapitalState(busy: true));
  final InvestorApi api;
  final bool Function() current;
  final void Function() onForbidden;
  int _generation = 0;
  bool _retired = false;
  @override
  Future<void> close() {
    _retired = true;
    _generation++;
    return super.close();
  }

  Future<void> load({bool more = false}) async {
    if (_retired || !current() || isClosed) return;
    final prior = state.value;
    if (more && (state.busy || prior?.nextCursor == null)) return;
    final gen = ++_generation;
    emit(_CapitalState(value: more ? prior : null, busy: true));
    try {
      final page = EquityCapital.fromJson(
        await api.equityCapital(before: more ? prior!.nextCursor : null),
      );
      if (!_retired && !isClosed && current() && gen == _generation) {
        emit(_CapitalState(value: more ? prior!.append(page) : page));
      }
    } catch (error) {
      if (!_retired && !isClosed && current() && gen == _generation) {
        // Fail closed: no stale protected data is kept after a failed request.
        emit(const _CapitalState(error: 'capital_unavailable'));
        if (error is ApiException && error.status == 403) onForbidden();
      }
    }
  }
}

/// Read-only capital balance and history that the owner records for this
/// investor. It is not a ledger balance, valuation or ownership percentage.
class EquityCapitalPage extends StatelessWidget {
  const EquityCapitalPage({super.key});
  @override
  Widget build(BuildContext context) {
    final strings = InvestorStrings.of(context);
    final access = context.watch<AccessBloc>();
    final auth = context.watch<AuthBloc>();
    final session = auth.state;
    if (!access.state.canAccessEquity ||
        session is! AuthAuthenticated ||
        !auth.isCurrentSession(session.account)) {
      return ScaffoldPage(
        screenId: 'EQ-04',
        illustration: ShehnatArt.bank,
        title: strings.equityCapitalTitle,
        purpose: strings.equityAccessRequired,
      );
    }
    final api = context.watch<InvestorApi>();
    return BlocProvider<_CapitalCubit>(
      key: ObjectKey(api),
      create: (_) => _CapitalCubit(
        api,
        () =>
            auth.isCurrentSession(session.account) &&
            !access.isClosed &&
            access.state.canAccessEquity,
        () => access.add(const AccessRefreshRequested()),
      )..load(),
      child: BlocBuilder<_CapitalCubit, _CapitalState>(
        builder: (context, state) => ScaffoldPage(
          screenId: 'EQ-04',
          illustration: ShehnatArt.bank,
          title: strings.equityCapitalTitle,
          purpose: strings.equityCapitalPurpose,
          layout: InvestorPageLayout.detail,
          children: [
            if (state.busy) const LinearProgressIndicator(),
            if (state.error != null)
              InvestorNotice(
                message: strings.equityCapitalFailed,
                tone: ShehnatCalloutTone.error,
              ),
            if (state.value != null) ...[
              ShehnatSummaryCard(
                title: strings.equityCapitalTitle,
                primary: ShehnatDisplayValue(
                  strings.infoRecordedCapitalBalance,
                  usdFromCents(state.value!.balanceCents),
                  numeric: true,
                ),
              ),
              if (state.value!.items.isEmpty)
                ShehnatEmptyState(
                  title: strings.equityCapitalNone,
                  illustration: ShehnatArt.bank,
                )
              else ...[
                ShehnatSectionHeader(title: strings.infoRecordedCapitalEntries),
                for (final row in state.value!.items)
                  InvestorCompactPanel(
                    key: ValueKey(row.id),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ShehnatTransactionTile(
                          title: strings.equityCapitalKind(row.kind),
                          amount: usdFromCents(row.amountCents),
                          timestamp: strings.equityCapitalEffective(
                            formatDateText(row.effectiveDate),
                          ),
                        ),
                        Text(
                          '${strings.infoEquityRecordedAt}: ${formatInstantText(context, row.recordedAt)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
              ],
              if (state.value!.nextCursor != null)
                ScreenButton(
                  label: strings.equityCapitalLoadMore,
                  onPressed: state.busy
                      ? null
                      : () => context.read<_CapitalCubit>().load(more: true),
                ),
            ],
            ScreenButton(
              label: strings.equityCapitalRefresh,
              onPressed: state.busy
                  ? null
                  : () => context.read<_CapitalCubit>().load(),
            ),
          ],
        ),
      ),
    );
  }
}
