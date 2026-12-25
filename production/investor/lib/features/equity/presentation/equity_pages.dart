import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show
        BlocProvider,
        MultiBlocProvider,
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
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';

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
      return _NoEquityAccess(
        screenId: 'EQ-01',
        illustration: ShehnatArt.portfolio,
        title: strings.equityTitle,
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
          builder: (context, state) => JourneyPage(
            id: 'EQ-01',
            title: strings.equityTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              if (state is ReadLoading<EquityAccess>) const InvestorLoading(),
              if (state is ReadFailed<EquityAccess>)
                InvestorNotice(
                  message: _refused(state.error)
                      ? strings.equityNoAccess
                      : strings.equityAccessFailed,
                  tone: ShehnatCalloutTone.error,
                ),
              if (state is ReadReady<EquityAccess> && state.value.eligible) ...[
                _DashboardSummary(
                  api: api,
                  auth: auth,
                  session: session,
                  access: context.read<AccessBloc>(),
                ),
                const SizedBox(height: ShehnatSpace.space2),
                InvestorCompactPanel(
                  title: strings.equityNotAvailableTitle,
                  child: InvestorDisclosureList(
                    items: strings.equityNotAvailable,
                  ),
                ),
                const SizedBox(height: ShehnatSpace.space2),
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
      ),
    );
  }
}

bool _refused(Object error) => error is ApiException && error.status == 403;

/// No figures, and the true reason: still checking, could not check, or not a
/// confirmed shareholder.
class _NoEquityAccess extends StatelessWidget {
  const _NoEquityAccess({
    required this.screenId,
    required this.title,
    required this.illustration,
  });
  final String screenId, title;
  final ShehnatArt illustration;

  @override
  Widget build(BuildContext context) {
    final strings = InvestorStrings.of(context);
    final access = context.watch<AccessBloc>().state;
    return JourneyPage(
      id: screenId,
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(switch (access) {
            AccessLoading() => strings.equityAccessChecking,
            AccessUnavailable() => strings.equityAccessUnknown,
            AccessReady() => strings.equityAccessRequired,
          }),
          const SizedBox(height: ShehnatSpace.space2),
          if (access is AccessLoading) const InvestorLoading(),
          if (access is AccessReady)
            InvestorNotice(message: strings.equityNoAccess),
          if (access is AccessUnavailable)
            ScreenButton(
              label: strings.equityRefreshAccess,
              onPressed: () =>
                  context.read<AccessBloc>().add(const AccessRefreshRequested()),
            ),
        ],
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
        emit(
          _StatementState(
            error: _refused(error)
                ? const InvestorStrings().equityNoAccess
                : const InvestorStrings().equityStatementFailed,
          ),
        );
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
      return _NoEquityAccess(
        screenId: 'EQ-07',
        illustration: ShehnatArt.documents,
        title: strings.equityTreasuryTitle,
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
        builder: (context, state) => JourneyPage(
          id: 'EQ-07',
          title: strings.equityTreasuryTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            if (state.busy) const InvestorLoading(),
            if (state.error != null)
              InvestorNotice(
                message: state.error!,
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
                  variant: ShehnatButtonVariant.secondary,
                  onPressed: state.busy
                      ? null
                      : () => context.read<_StatementCubit>().load(more: true),
                ),
            ],
            ScreenButton(
              label: strings.equityRefreshStatement,
              variant: ShehnatButtonVariant.secondary,
              onPressed: state.busy
                  ? null
                  : () => context.read<_StatementCubit>().load(),
            ),
          ],
          ),
        ),
      ),
    );
  }
}

/// The investor's own recorded capital balance, then the first page of their
/// posted distributions. The two are never added together; distribution counts
/// and totals cover loaded rows only.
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

  bool _current() =>
      auth.isCurrentSession(session.account) &&
      !access.isClosed &&
      access.state.canAccessEquity;
  void _onForbidden() => access.add(const AccessRefreshRequested());

  @override
  Widget build(BuildContext context) {
    final strings = InvestorStrings.of(context);
    return MultiBlocProvider(
      key: ObjectKey(api),
      providers: [
        BlocProvider<_CapitalCubit>(
          create: (_) => _CapitalCubit(api, _current, _onForbidden)..load(),
        ),
        BlocProvider<_StatementCubit>(
          create: (_) => _StatementCubit(api, _current, _onForbidden)..load(),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BlocBuilder<_CapitalCubit, _CapitalState>(
            builder: (context, state) => _DashboardSection(
              busy: state.busy,
              error: state.error,
              child: switch (state.value) {
                null => null,
                final capital => ShehnatSummaryCard(
                  title: strings.equityCapitalTitle,
                  primary: ShehnatDisplayValue(
                    strings.infoRecordedCapitalBalance,
                    usdFromCents(capital.balanceCents),
                    numeric: true,
                  ),
                  metadata: [strings.equityRecordScope],
                ),
              },
            ),
          ),
          ScreenButton(
            label: strings.equityCapitalBalance,
            illustration: ShehnatArt.bank,
            variant: ShehnatButtonVariant.secondary,
            onPressed: () => context.push('/profile/equity/capital'),
          ),
          const SizedBox(height: ShehnatSpace.space2),
          BlocBuilder<_StatementCubit, _StatementState>(
            builder: (context, state) => _DashboardSection(
              busy: state.busy,
              error: state.error,
              child: switch (state.value) {
                null => null,
                final value when value.items.isEmpty => ShehnatEmptyState(
                  title: strings.equityNoDistributions,
                  illustration: ShehnatArt.documents,
                ),
                final value => ShehnatSummaryCard(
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
              },
            ),
          ),
          ScreenButton(
            label: strings.equityPostedDistributions,
            illustration: ShehnatArt.documents,
            variant: ShehnatButtonVariant.secondary,
            onPressed: () => context.push('/profile/equity/treasury'),
          ),
        ],
      ),
    );
  }
}

class _DashboardSection extends StatelessWidget {
  const _DashboardSection({
    required this.busy,
    required this.error,
    required this.child,
  });
  final bool busy;
  final String? error;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (busy) const InvestorLoading(),
      if (error != null)
        InvestorNotice(message: error!, tone: ShehnatCalloutTone.error),
      ?child,
      const SizedBox(height: ShehnatSpace.space1),
    ],
  );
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
        emit(
          _CapitalState(
            error: _refused(error)
                ? const InvestorStrings().equityNoAccess
                : const InvestorStrings().equityCapitalFailed,
          ),
        );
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
      return _NoEquityAccess(
        screenId: 'EQ-04',
        illustration: ShehnatArt.bank,
        title: strings.equityCapitalTitle,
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
        builder: (context, state) => JourneyPage(
          id: 'EQ-04',
          title: strings.equityCapitalTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            if (state.busy) const InvestorLoading(),
            if (state.error != null)
              InvestorNotice(
                message: state.error!,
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
                metadata: [strings.equityRecordScope],
              ),
              const SizedBox(height: ShehnatSpace.space1),
              // An empty list never explains away a recorded balance.
              if (state.value!.items.isEmpty &&
                  state.value!.balanceCents != '0')
                InvestorNotice(
                  message: strings.equityCapitalEntriesMissing,
                  tone: ShehnatCalloutTone.attention,
                )
              else if (state.value!.items.isEmpty)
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
                  variant: ShehnatButtonVariant.secondary,
                  onPressed: state.busy
                      ? null
                      : () => context.read<_CapitalCubit>().load(more: true),
                ),
            ],
            ScreenButton(
              label: strings.equityCapitalRefresh,
              variant: ShehnatButtonVariant.secondary,
              onPressed: state.busy
                  ? null
                  : () => context.read<_CapitalCubit>().load(),
            ),
          ],
          ),
        ),
      ),
    );
  }
}
