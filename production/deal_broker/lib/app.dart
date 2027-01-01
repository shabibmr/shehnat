import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'core/ui/broker_ledger.dart';
import 'features/access/domain/access_repository.dart';
import 'features/access/data/broker_access_repository.dart';
import 'features/onboarding/domain/registration.dart';
import 'features/listings/data/listings_repository.dart';
import 'core/data/api_client.dart';
import 'features/expenses/data/expense_repository.dart';
import 'features/expenses/data/secure_expense_store.dart';
import 'features/expenses/presentation/shipment_expenses_page.dart';
import 'features/sales/data/sales_repository.dart';
import 'features/sales/data/secure_sales_store.dart';
import 'features/sales/presentation/shipment_sales_page.dart';
import 'features/settlement/data/settlement_repository.dart';
import 'features/settlement/presentation/settlement_pages.dart';
import 'features/funding/data/funding_repository.dart';
import 'features/funding/data/secure_deposit_store.dart';
import 'features/funding/domain/funding.dart';
import 'features/funding/presentation/listing_funding_page.dart';
import 'features/operations/data/shipment_repository.dart';
import 'features/operations/presentation/operations_dashboard.dart';
import 'features/operations/presentation/shipment_pages.dart';
import 'features/listings/presentation/broker_overview_page.dart';
import 'features/listings/presentation/owned_listings_page.dart';
import 'features/listings/presentation/listing_detail_page.dart';
import 'features/bank_accounts/data/bank_account_repository.dart';
import 'features/bank_accounts/presentation/bank_accounts_page.dart';
import 'features/wallet/data/wallet_repository.dart';
import 'features/wallet/presentation/wallet_page.dart';
import 'features/approvals/data/listing_review_repository.dart';
import 'features/approvals/presentation/listing_review_page.dart';
import 'features/planning/data/planning_repository.dart';
import 'features/planning/domain/listing_plan.dart';
import 'features/planning/presentation/shipment_plan_editor.dart';
import 'features/planning/presentation/plan_review_page.dart';
import 'features/access/presentation/bloc/access_bloc.dart';
import 'features/access/presentation/bloc/access_event.dart';
import 'features/access/presentation/bloc/access_state.dart';

class DealBrokerApp extends StatefulWidget {
  const DealBrokerApp({super.key, this.repository = const LockedAccessRepository(), this.initialLocation = '/access', this.onSignOut, this.profileRepository});
  final AccessRepository repository;
  final BrokerAccessRepository? profileRepository;
  final String initialLocation;
  final VoidCallback? onSignOut;
  @override
  State<DealBrokerApp> createState() => _DealBrokerAppState();
}

class _DealBrokerAppState extends State<DealBrokerApp> {
  late final AccessBloc access;
  late final GoRouter router;
  late final StreamSubscription<AccessState> subscription;
  Locale locale = const Locale('en');
  bool _scopeReplaced = false;
  late final ListingsRepository? listings;
  late final ListingReviewRepository? reviews;
  late final PlanningRepository? planning;
  late final BankAccountRepository? banks;
  late final WalletRepository? wallet;

  @override
  void initState() {
    super.initState();
    access = AccessBloc(widget.repository);
    final api=widget.profileRepository?.api;
    // Each command is allowlisted independently; no alternate plan writer.
    listings=api==null?null:ListingsRepository(api,post:(path,body) async {
      if(path!='/api/v1/me/listings'||body.isNotEmpty)throw StateError('Listing command unavailable');
      return api.post(path,body);
    },put:(_,_) async => throw StateError('Alternate plan writer unavailable'),allowPlanSave:false);
    // Reopen and revised-terms responses retain independent server approval.
    reviews=api==null?null:ListingReviewRepository(api,(path,body) async {
      if(!RegExp(r'^/api/v1/me/listings/[0-9a-fA-F-]{36}/(reopen|terms-response)$').hasMatch(path)){
        throw StateError('Review command unavailable');
      }
      return api.post(path,body);
    },allowWithdraw:false);
    // Save and submit for review only; evidence uploads remain blocked.
    planning=api==null?null:PlanningRepository(api,
      post:(path,body) async {
        if(!RegExp(r'^/api/v1/me/listings/[0-9a-fA-F-]{36}/submit$').hasMatch(path)){
          throw StateError('Planning POST unavailable');
        }
        return api.post(path,body);
      },
      put:(path,body) async {
        if(!RegExp(r'^/api/v1/me/listings/[0-9a-fA-F-]{36}/plan$').hasMatch(path)){
          throw StateError('Planning command unavailable');
        }
        return api.put(path,body);
      },allowUpload:false);
    // Own bank accounts; the only upload allowed here is a bank proof.
    banks=api==null?null:BankAccountRepository(api,(path,body) async {
      final allowed=path=='/api/v1/me/bank-accounts'||
        (path=='/api/v1/me/documents'&&body['documentType']=='bank_proof')||
        RegExp(r'^/api/v1/me/bank-accounts/[0-9a-fA-F-]{36}/remove$').hasMatch(path);
      if(!allowed)throw StateError('Bank command unavailable');
      return api.post(path,body);
    });
    // Own Wallet; the only command is a reviewed Withdrawal request.
    wallet=api==null?null:WalletRepository(api,(path,body,{idempotencyKey}) async {
      if(path!='/api/v1/me/withdrawals/reviewed')throw StateError('Wallet command unavailable');
      return api.post(path,body,idempotencyKey:idempotencyKey);
    },storage:const PlatformDepositStorage());
    router = GoRouter(
      initialLocation: widget.initialLocation,
      redirect: (context, state) {
        final approved = !_scopeReplaced && access.state is AccessApproved && widget.profileRepository?.isCurrent!=false;
        final locked = state.matchedLocation == '/access';
        if (!approved && !locked) return '/access';
        if (approved && locked) return '/overview';
        return null;
      },
      routes: [
        GoRoute(path: '/access', builder: (context, state) => const _AccessPage()),
        GoRoute(path: '/profile', builder: (context, state) => _ApprovedProfilePage(repository: widget.profileRepository)),
        GoRoute(path: '/listings/:id', builder: (context,state) {
          final repo=listings,id=state.pathParameters['id']!;
          if(repo==null||!repo.isCurrent)return const _AccessPage();
          final planner=planning;
          return ListingDetailPage(repository:repo,id:id,onReview:()async{await context.push('/listings/$id/review');},
            openPlanEditor:planner==null||!planner.allowWrites?null:(detail,basics) async {
              if(!context.mounted||!planner.isCurrent||detail.listing.id!=id)return false;
              await planner.requireWriter();
              final current=await planner.detail(id);
              if(current['listing']['status']!='draft'||current['listing']['version']!=detail.listing.version){
                throw StateError('Draft changed');
              }
              requireEditablePlanShape(current);
              if(!context.mounted||!planner.isCurrent)return false;
              final handoff=_PlanningHandoff(planner,id,detail.listing.version,Map.unmodifiable(basics));
              final saved=await context.push<SavedPlan>('/listings/$id/edit-plan',extra:handoff);
              if(!context.mounted||!planner.isCurrent||saved==null||saved.id!=id||saved.version!=handoff.version+1)return false;
              await context.push('/listings/$id/saved-revision',extra:_SavedRevisionHandoff(planner,saved));
              return planner.isCurrent;
            },
            onCompletion:()=>context.push('/listings/$id/completion'),onFunding:()=>context.push('/listings/$id/funding'),onPlan:()=>context.push('/listings/$id/plan'),onSavedRevision:()async{await context.push('/listings/$id/saved-revision');});
        }),
        GoRoute(path:'/listings/:id/edit-plan',builder:(context,state){
          final repo=planning,extra=state.extra,id=state.pathParameters['id']!;
          if(repo==null||!repo.allowWrites||!repo.isCurrent||extra is! _PlanningHandoff||
              !identical(extra.repository,repo)||extra.id!=id){
            return const _AccessPage();
          }
          return ShipmentPlanEditor(key:ValueKey(extra),repository:repo,id:id,basics:extra.basics,
            expectedVersion:extra.version,onSaved:(saved){
              if(context.mounted&&repo.isCurrent&&saved.id==id&&saved.version==extra.version+1){
                context.pop(saved);
              }
            });
        }),
        for(final preview in [false,true])
          GoRoute(path:preview?'/listings/:id/saved-revision':'/listings/:id/plan',builder:(context,state){
            final repo=planning,id=state.pathParameters['id']!;
            if(repo==null||!repo.isCurrent)return const _AccessPage();
            final extra=state.extra;
            if(extra!=null&&(!preview||extra is! _SavedRevisionHandoff||
                !identical(extra.repository,repo)||extra.saved.id!=id)){
              return const _AccessPage();
            }
            return _SavedPlanningRoute(key:ValueKey((repo,id,preview,extra)),repository:repo,id:id,
              preview:preview,confirmed:extra is _SavedRevisionHandoff?extra.saved:null);
          }),
        GoRoute(path:'/listings/:id/funding',builder:(context,state){
          final api=widget.profileRepository?.api,id=state.pathParameters['id']!;
          if(api==null||!api.session.isCurrent)return const _AccessPage();
          return Scaffold(appBar:AppBar(title:Text(_label(context,'Funding','التمويل'))),
            body:_Batch3ReadScope(key:ValueKey((api,id,'funding')),api:api,builder:(actor)=>
              ListingFundingPage(repository:FundingRepository(api,(_,_,{idempotencyKey})async=>throw StateError('Deposit disabled'),
                actorId:actor,store:const SecureDepositIntentStore(PlatformDepositStorage()),newKey:secureDepositKey),listingId:id)));
        }),
        GoRoute(path:'/listings/:id/shipments/:shipmentId',builder:(context,state){
          final api=widget.profileRepository?.api,id=state.pathParameters['id']!,shipment=state.pathParameters['shipmentId']!;
          if(api==null||!api.session.isCurrent)return const _AccessPage();
          return Scaffold(appBar:AppBar(title:Text(_label(context,'Shipment execution','تنفيذ الشحنة'))),
            body:_Batch3ReadScope(key:ValueKey((api,id,shipment)),api:api,builder:(actor)=>
              ShipmentExecutionPage(repository:_readShipments(api,actor),listingId:id,shipmentId:shipment,
                onExpenses:()=>context.push('/listings/$id/shipments/$shipment/expenses'),onSales:()=>context.push('/listings/$id/shipments/$shipment/sales'))));
        }),
        for(final expenses in [true,false])
          GoRoute(path:expenses?'/listings/:id/shipments/:shipmentId/expenses':'/listings/:id/shipments/:shipmentId/sales',builder:(context,state){
            final api=widget.profileRepository?.api,id=state.pathParameters['id']!,shipment=state.pathParameters['shipmentId']!;
            if(api==null||!api.session.isCurrent)return const _AccessPage();
            return Scaffold(appBar:AppBar(title:Text(expenses?_label(context,'Expenses','المصروفات'):_label(context,'Sales','المبيعات'))),
              body:_Batch3ReadScope(key:ValueKey((api,id,shipment,expenses)),api:api,builder:(actor)=>expenses
                ?ShipmentExpensesPage(repository:ExpenseRepository(api,(_,_,{idempotencyKey})async=>throw StateError('Expense commands disabled'),
                    actorId:actor,store:const SecureExpenseIntentStore(PlatformExpenseStorage()),newKey:()=>throw StateError('Expense commands disabled')),
                    listingId:id,shipmentId:shipment)
                :ShipmentSalesPage(repository:SalesRepository(api,post:(_,_,{idempotencyKey})async=>throw StateError('Sales commands disabled'),
                    patch:(_,_)async=>throw StateError('Sales commands disabled'),actorId:actor,
                    store:const SecureSalesIntentStore(PlatformSalesStorage()),newKey:()=>throw StateError('Sales commands disabled')),
                    listingId:id,shipmentId:shipment)));
          }),
        GoRoute(path:'/listings/:id/completion',builder:(context,state){
          final api=widget.profileRepository?.api,id=state.pathParameters['id']!;
          if(api==null||!api.session.isCurrent)return const _AccessPage();
          return Scaffold(appBar:AppBar(title:Text(_label(context,'Financial summary','الملخص المالي'))),
            body:_Batch3ReadScope(key:ValueKey((api,id,'completion')),api:api,builder:(actor)=>
              ListingCompletionPage(repository:SettlementRepository(api,actorId:actor),listingId:id)));
        }),
        GoRoute(path:'/financial-history',builder:(context,state){
          final api=widget.profileRepository?.api;
          if(api==null||!api.session.isCurrent)return const _AccessPage();
          return Scaffold(appBar:AppBar(title:Text(_label(context,'Financial history','السجل المالي'))),
            body:_Batch3ReadScope(key:ValueKey((api,'financial-history')),api:api,builder:(actor)=>
              SettlementHistoryPage(repository:SettlementRepository(api,actorId:actor),onOpen:(id)=>context.push('/listings/$id/completion'))));
        }),
        GoRoute(path: '/listings/:id/review', builder: (context,state) {
          final repo=reviews,id=state.pathParameters['id']!;
          if(repo==null||!repo.isCurrent)return const _AccessPage();
          return Scaffold(appBar:AppBar(title:Text(_label(context,'Listing review','مراجعة الصفقة'))),
            body:ListingReviewPage(repository:repo,listingId:id,onEdit:()=>context.go('/listings/$id')));
        }),
        GoRoute(path:'/bank-accounts',builder:(context,state){
          final repo=banks;
          if(repo==null||!repo.isCurrent)return const _AccessPage();
          return Scaffold(appBar:AppBar(title:Text(_label(context,'Bank accounts','الحسابات المصرفية'))),
            body:BankAccountsPage(repository:repo));
        }),
        for (var i = 0; i < _sections.length; i++)
          GoRoute(path: _sections[i].path, builder: (context, state) => _WorkspacePage(index: i,onSignOut:widget.onSignOut,showProfile:widget.profileRepository!=null,listings:listings,wallet:wallet,api:widget.profileRepository?.api)),
      ],
    );
    subscription = access.stream.listen((_) => router.refresh());
    access.add(const AccessRequested());
  }

  @override
  void didUpdateWidget(covariant DealBrokerApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Repository replacement must use a new app key; otherwise lock old scope.
    if (!identical(oldWidget.repository, widget.repository) || !identical(oldWidget.profileRepository, widget.profileRepository)) {
      _scopeReplaced = true;
      access.add(const AccessInvalidated());
      router.refresh();
    }
  }

  @override
  void dispose() {
    unawaited(subscription.cancel());
    router.dispose();
    unawaited(access.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: access,
    child: MaterialApp.router(
      title: 'SHEHNAT',
      theme: shehnatTheme(arabic: locale.languageCode == 'ar'),
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        cupertino.GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) => Column(children: [
        Expanded(child: child ?? const SizedBox.shrink()),
        Material(
          child: TextButton(
            onPressed: () => setState(() => locale = Locale(locale.languageCode == 'en' ? 'ar' : 'en')),
            child: Text(locale.languageCode == 'en' ? 'العربية' : 'English'),
          ),
        ),
      ]),
    ),
  );
}

String _label(BuildContext context, String en, String ar) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

class _AccessPage extends StatelessWidget {
  const _AccessPage();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SHEHNAT')),
    body: Center(child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_label(context, 'Deal Broker access unavailable', 'الوصول إلى وسيط الصفقات غير متاح')),
        Text(_label(context, 'Authentication and approval integration required.', 'يلزم ربط تسجيل الدخول والموافقة.')),
        BlocBuilder<AccessBloc, AccessState>(builder: (context, state) =>
          state is AccessLoading ? const CircularProgressIndicator() :
          FilledButton(onPressed: () => context.read<AccessBloc>().add(const AccessRequested()),
            child: Text(_label(context, 'Retry', 'إعادة المحاولة')))),
      ]),
    )),
  );
}

class _Section {
  const _Section(this.path, this.en, this.ar, this.icon);
  final String path, en, ar;
  final IconData icon;
}
const _sections = [
  _Section('/overview', 'Overview', 'نظرة عامة', Icons.dashboard_outlined),
  _Section('/listings', 'Listings', 'القوائم', Icons.list_alt),
  _Section('/shipments', 'Shipments', 'الشحنات', Icons.local_shipping_outlined),
  _Section('/wallet', 'Wallet', 'المحفظة', Icons.account_balance_wallet_outlined),
];

class _WorkspacePage extends StatelessWidget {
  const _WorkspacePage({required this.index,this.onSignOut,required this.showProfile,this.listings,this.wallet,this.api});
  final WalletRepository? wallet;
  final BrokerApiClient? api;
  final ListingsRepository? listings;
  final bool showProfile;
  final int index;
  final VoidCallback? onSignOut;
  @override
  Widget build(BuildContext context) {
    final section = _sections[index];
    void select(int next) => context.go(_sections[next].path);
    return Scaffold(
      appBar: AppBar(title: Text(_label(context, section.en, section.ar)),actions:[if(api!=null&&api!.session.isCurrent)TextButton(onPressed:()=>context.push('/financial-history'),child:Text(_label(context,'Financial history','السجل المالي'))),if(showProfile) TextButton(onPressed:()=>context.go('/profile'),child:Text(_label(context,'Profile','الملف الشخصي'))),if(onSignOut!=null) TextButton(onPressed:onSignOut,child:Text(_label(context,'Sign out','تسجيل الخروج')))]),
      body: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 840;
        final repo=listings;
        final money=wallet;
        final Widget content = repo!=null&&repo.isCurrent&&index==0
          ? BrokerOverviewPage(repository:repo,onListings:()=>context.go('/listings'))
          : repo!=null&&repo.isCurrent&&index==1
          ? OwnedListingsPage(repository:repo,onOpen:(listing)=>context.push('/listings/${listing.id}'),canCreate:repo.allowCreate)
          : index==2&&api!=null&&api!.session.isCurrent
          ? _Batch3ReadScope(key:ObjectKey(api),api:api!,builder:(actor)=>OperationsDashboard(
              repository:_readShipments(api!,actor),onOpen:(id,shipment)=>context.push('/listings/$id/shipments/$shipment')))
          : index==3&&money!=null&&money.isCurrent
          ? WalletPage(repository:money,onBankAccounts:()async{await context.push('/bank-accounts');})
          : Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_label(context, 'Features pending integration', 'الميزات قيد الربط')),
          ]),
        ));
        if (!wide) {
          return Column(children: [
          Expanded(child: content),
          NavigationBar(selectedIndex: index, onDestinationSelected: select,
            destinations: [for (final s in _sections)
              NavigationDestination(icon: Icon(s.icon), label: _label(context, s.en, s.ar))]),
          ]);
        }
        return Row(children: [
          NavigationRail(selectedIndex: index, onDestinationSelected: select,
            labelType: NavigationRailLabelType.all,
            destinations: [for (final s in _sections)
              NavigationRailDestination(icon: Icon(s.icon), label: Text(_label(context, s.en, s.ar)))]),
          const VerticalDivider(width: 1),
          Expanded(child: content),
        ]);
      }),
    );
  }
}

class _ApprovedProfilePage extends StatefulWidget {
  const _ApprovedProfilePage({required this.repository});
  final BrokerAccessRepository? repository;
  @override State<_ApprovedProfilePage> createState()=>_ApprovedProfilePageState();
}

class _ApprovedProfilePageState extends State<_ApprovedProfilePage> {
  Map<String,dynamic>? profile;
  bool loading=true;
  @override void initState(){super.initState();unawaited(load());}
  Future<void> load() async {
    final repository=widget.repository;
    setState((){profile=null;loading=true;});
    try{
      final result=await repository?.approvedProfile();
      if(mounted&&repository!=null&&repository.isCurrent&&identical(repository,widget.repository)){
        setState(()=>profile=result);
      }
    }catch(_){/* Fail closed; never expose raw errors. */}
    finally{if(mounted)setState(()=>loading=false);}
  }
  @override Widget build(BuildContext context){
    final value=widget.repository?.isCurrent==true?profile:null;
    return Scaffold(
      appBar:AppBar(title:Text(_label(context,'Broker profile','الملف التجاري')),
        leading:IconButton(icon:const Icon(Icons.arrow_back),onPressed:()=>context.go('/overview')),
        actions:[TextButton(onPressed:loading?null:load,child:Text(_label(context,'Refresh','تحديث')))]),
      body:loading?const Center(child:CircularProgressIndicator()):value==null?
        Center(child:Text(_label(context,'Approved profile unavailable','الملف المعتمد غير متاح'))):
        ListView(padding:const EdgeInsets.all(24),children:[
          BrokerHeroCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(_label(context,'Listing capacity model (ADR 0026)','نموذج سعة الصفقات (ADR 0026)'),
              style:Theme.of(context).textTheme.labelSmall?.copyWith(color:BrokerLedgerColors.goldOnBrand)),
            const SizedBox(height:6),
            Text(value['trading_name'] as String,
              style:Theme.of(context).textTheme.headlineSmall?.copyWith(color:Colors.white,fontWeight:FontWeight.w700)),
            const SizedBox(height:6),
            Text(_label(context,'Role: active','الدور: نشط'),
              style:Theme.of(context).textTheme.bodyMedium?.copyWith(color:Colors.white.withValues(alpha:0.85))),
          ])),
          const SizedBox(height:ShehnatSpace.space2),
          ShehnatPanel(title:_label(context,'Trading profile','الملف التجاري'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            if(value['registration_number'] is String)BrokerKvRow(label:_label(context,'Registration number','رقم التسجيل'),value:value['registration_number'] as String),
            if(value['trading_activities'] is String)BrokerKvRow(label:_label(context,'Activities','الأنشطة'),value:value['trading_activities'] as String),
            if(value['years_of_experience'] is int)BrokerKvRow(label:_label(context,'Years of experience','سنوات الخبرة'),value:'${value['years_of_experience']}'),
            if(value['previous_shipment_count'] is int)BrokerKvRow(label:_label(context,'Previous shipments','الشحنات السابقة'),value:'${value['previous_shipment_count']}'),
            if(value['version'] is int)BrokerKvRow(label:_label(context,'Profile version','نسخة الملف'),value:'v${value['version']}'),
            if(approvedExposureUsd(value['exposure_limit']) case final String amount)
              BrokerKvRow(label:_label(context,'Approved exposure limit','حد التعرض المعتمد'),value:amount,showDivider:false)
            else BrokerKvRow(label:_label(context,'Approved exposure limit','حد التعرض المعتمد'),value:_label(context,'Unavailable','غير متاح'),showDivider:false),
          ])),
          const SizedBox(height:ShehnatSpace.space2),
          ShehnatCallout(message:_label(context,'Used and available exposure unavailable','التعرض المستخدم والمتاح غير متاح')),
          const SizedBox(height:ShehnatSpace.space1),
          ShehnatCallout(message:_label(context,'Profile amendments require an authorized workflow.','تعديل الملف يتطلب إجراء معتمداً.')),
        ]),
    );
  }
}

class _SavedPlanningRoute extends StatefulWidget {
  const _SavedPlanningRoute({super.key,required this.repository,required this.id,required this.preview,this.confirmed});
  final SavedPlan? confirmed;
  final PlanningRepository repository;
  final String id;
  final bool preview;
  @override State<_SavedPlanningRoute> createState()=>_SavedPlanningRouteState();
}
class _SavedPlanningRouteState extends State<_SavedPlanningRoute> {
  late final Future<PlanJson> detail=_load();
  Future<PlanJson> _load()async{
    final repo=widget.repository;
    if(await resolveAccountAccess(repo.api)!=AccountAccess.approved)throw StateError('Access unavailable');
    final confirmed=widget.confirmed;
    final value=confirmed==null?await repo.detail(widget.id):await repo.review(confirmed);
    if(await resolveAccountAccess(repo.api)!=AccountAccess.approved||!repo.isCurrent){
      throw StateError('Access changed');
    }
    return value;
  }
  @override Widget build(BuildContext context)=>FutureBuilder<PlanJson>(future:detail,builder:(context,s){
    if(s.connectionState!=ConnectionState.done)return const Scaffold(body:Center(child:CircularProgressIndicator()));
    final value=s.data;
    if(value!=null&&!s.hasError&&widget.repository.isCurrent){
      try{
        final saved=widget.confirmed??SavedPlan.fromDetail(widget.id,value);
        if(widget.preview){
          return Scaffold(appBar:AppBar(title:Text(_label(context,'Saved revision','النسخة المحفوظة'))),
            body:PlanReviewPage(repository:widget.repository,saved:saved,onSubmitted:(){
              if(!context.mounted||!widget.repository.isCurrent)return;
              if(context.canPop()){context.pop();}else{context.go('/listings/${widget.id}');}
            }));
        }
        final plan=value['plan'] as Map;
        final buyer=(value['parties'] as List).whereType<Map>().where((p)=>p['role_code']=='buyer').single;
        final basics=<String,dynamic>{'name':plan['name'],'categoryId':plan['category_id'],
          'originCountryId':plan['origin_country_id'],'destinationCountryId':plan['destination_country_id'],
          'buyerName':buyer['counterparty_name'],'buyerCountryId':buyer['country_id']};
        return ShipmentPlanEditor(repository:widget.repository,id:widget.id,basics:basics,expectedVersion:saved.version,onSaved:(_){},editable:false);
      }catch(_){/* Unsupported saved shape remains unavailable. */}
    }
    return Scaffold(appBar:AppBar(title:Text(_label(context,'Shipment plan','خطة الشحن'))),
      body:Center(child:Text(_label(context,'Saved draft unavailable','المسودة المحفوظة غير متاحة'))));
  });
}

/// In-memory handoff, bound to the exact current repository and draft version.
class _PlanningHandoff {
  const _PlanningHandoff(this.repository,this.id,this.version,this.basics);
  final PlanningRepository repository;
  final String id;
  final int version;
  final PlanJson basics;
}

class _SavedRevisionHandoff {
  const _SavedRevisionHandoff(this.repository,this.saved);
  final PlanningRepository repository;
  final SavedPlan saved;
}

ShipmentRepository _readShipments(BrokerApiClient api,String actor)=>ShipmentRepository(api,(_,_)async=>throw StateError('Execution disabled'),actorId:actor);

/// Current-session actor is resolved from the server, never route extras.
class _Batch3ReadScope extends StatefulWidget {
  const _Batch3ReadScope({super.key,required this.api,required this.builder});
  final BrokerApiClient api;
  final Widget Function(String actor) builder;
  @override State<_Batch3ReadScope> createState()=>_Batch3ReadScopeState();
}
class _Batch3ReadScopeState extends State<_Batch3ReadScope>{
  late final Future<String> actor=_load();
  Future<String> _load()async{
    final api=widget.api;
    if(await resolveAccountAccess(api)!=AccountAccess.approved)throw StateError('Access unavailable');
    final account=await api.get('/api/v1/me');
    if(!api.session.isCurrent||account['accountType']!='customer')throw StateError('Session changed');
    return fundingId(account['id']);
  }
  Widget? content;
  @override Widget build(BuildContext context)=>FutureBuilder<String>(future:actor,builder:(context,s){
    if(!widget.api.session.isCurrent||s.hasError)return Center(child:Text(_label(context,'Access unavailable','الوصول غير متاح')));
    if(!s.hasData)return const Center(child:CircularProgressIndicator());
    return content??=widget.builder(s.data!);
  });
}
