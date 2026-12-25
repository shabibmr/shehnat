// Development-only standalone target. No application routes, authentication,
// preferences, API clients, repositories, or real financial actions.
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/activity/presentation/activity_preview_row.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/kyc/presentation/verification_stepper.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/shipment_timeline.dart';
import 'package:shehnat_investor/screens/shell.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/widgets/investor_decorative_motion.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
import 'package:shehnat_investor/widgets/opportunity_card.dart';
import 'package:shehnat_investor/widgets/opportunity_card_surface.dart';
import 'package:shehnat_investor/widgets/shared.dart';

void main() {
  if (!kDebugMode) {
    throw UnsupportedError('Component gallery is debug-only.');
  }
  runApp(const InvestorComponentGallery());
}

enum GallerySection {
  layout,
  navigation,
  cards,
  buttons,
  inputs,
  financial,
  shipment,
  feedback,
  illustrations,
  motion,
}

enum GalleryState {
  ready,
  loading,
  empty,
  error,
  restricted,
  disabled,
  success,
}

typedef GallerySettings = ({
  bool dark,
  bool arabic,
  bool rtl,
  bool demo,
  bool reduced,
  double width,
  double scale,
  GallerySection section,
  GalleryState state,
  int tab,
  int replay,
  String action,
});

class GalleryCubit extends Cubit<GallerySettings> {
  GalleryCubit()
    : super((
        dark: false,
        arabic: false,
        rtl: false,
        demo: false,
        reduced: false,
        width: 390,
        scale: 1,
        section: GallerySection.cards,
        state: GalleryState.ready,
        tab: 0,
        replay: 0,
        action: '',
      ));

  void change({
    bool? dark,
    bool? arabic,
    bool? rtl,
    bool? demo,
    bool? reduced,
    double? width,
    double? scale,
    GallerySection? section,
    GalleryState? sampleState,
    int? tab,
    bool replay = false,
    String? action,
  }) => emit((
    dark: dark ?? state.dark,
    arabic: arabic ?? state.arabic,
    rtl: rtl ?? state.rtl,
    demo: demo ?? state.demo,
    reduced: reduced ?? state.reduced,
    width: width ?? state.width,
    scale: scale ?? state.scale,
    section: section ?? state.section,
    state: sampleState ?? state.state,
    tab: tab ?? state.tab,
    replay: state.replay + (replay ? 1 : 0),
    action: action ?? state.action,
  ));
}

class InvestorComponentGallery extends StatelessWidget {
  const InvestorComponentGallery({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => GalleryCubit(),
    child: BlocBuilder<GalleryCubit, GallerySettings>(
      builder: (context, settings) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SHEHNAT Component Gallery',
        theme: settings.arabic
            ? shehnatTheme(mint: settings.dark, arabic: true)
            : investorTheme(mint: settings.dark),
        themeAnimationStyle: settings.reduced
            ? AnimationStyle.noAnimation
            : null,
        // Applied above the navigator so dialogs follow the chosen text size
        // and motion setting, not only the preview.
        builder: (context, child) {
          final host = MediaQuery.of(context);
          return MediaQuery(
            data: host.copyWith(
              textScaler: TextScaler.linear(settings.scale),
              disableAnimations: settings.reduced || host.disableAnimations,
            ),
            child: Directionality(
              textDirection: settings.rtl
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: child!,
            ),
          );
        },
        home: _Gallery(settings: settings),
      ),
    ),
  );
}

const _sections = <GallerySection, (String, String)>{
  GallerySection.layout: ('Layout', 'التخطيط'),
  GallerySection.navigation: ('Navigation', 'التنقل'),
  GallerySection.cards: ('Cards', 'البطاقات'),
  GallerySection.buttons: ('Buttons', 'الأزرار'),
  GallerySection.inputs: ('Inputs', 'حقول الإدخال'),
  GallerySection.financial: ('Financial', 'المعلومات المالية'),
  GallerySection.shipment: ('Shipments', 'الشحنات'),
  GallerySection.feedback: ('Feedback', 'الحالات والتنبيهات'),
  GallerySection.illustrations: ('Illustrations', 'الرسوم'),
  GallerySection.motion: ('Motion', 'الحركة'),
};

class _Gallery extends StatelessWidget {
  const _Gallery({required this.settings});
  final GallerySettings settings;

  String tr(String en, String ar) => settings.arabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<GalleryCubit>();
    final s = settings;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Component gallery', 'معرض المكونات'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InvestorNotice(
                message: tr(
                  'Development only • Synthetic fixtures • No transactions',
                  'للتطوير فقط • بيانات تجريبية • لا معاملات',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    key: const Key('gallery-dark'),
                    label: Text(tr('Dark Mint', 'داكن')),
                    selected: s.dark,
                    onSelected: (v) => cubit.change(dark: v),
                  ),
                  FilterChip(
                    key: const Key('gallery-arabic'),
                    label: Text(tr('Arabic samples', 'نصوص عربية تجريبية')),
                    selected: s.arabic,
                    onSelected: (v) => cubit.change(arabic: v, rtl: s.rtl),
                  ),
                  FilterChip(
                    key: const Key('gallery-rtl'),
                    label: Text(tr('RTL', 'من اليمين إلى اليسار')),
                    selected: s.rtl,
                    onSelected: (v) => cubit.change(rtl: v),
                  ),
                  FilterChip(
                    key: const Key('gallery-demo'),
                    label: Text(tr('Demo presentation', 'عرض تجريبي')),
                    selected: s.demo,
                    onSelected: (v) => cubit.change(demo: v, action: ''),
                  ),
                  FilterChip(
                    key: const Key('gallery-reduced'),
                    label: Text(tr('Reduced motion', 'تقليل الحركة')),
                    selected: s.reduced,
                    onSelected: (v) => cubit.change(reduced: v),
                  ),
                  for (final width in [320.0, 390.0, 768.0, 1200.0])
                    ChoiceChip(
                      key: ValueKey('gallery-width-${width.toInt()}'),
                      label: Text('${width.toInt()} px'),
                      selected: s.width == width,
                      onSelected: (_) => cubit.change(width: width),
                    ),
                  for (final scale in [1.0, 1.15, 1.5, 2.0])
                    ChoiceChip(
                      key: ValueKey('gallery-scale-$scale'),
                      label: Text('${(scale * 100).round()}%'),
                      selected: s.scale == scale,
                      onSelected: (_) => cubit.change(scale: scale),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in _sections.entries)
                    ChoiceChip(
                      key: ValueKey('gallery-section-${entry.key.name}'),
                      label: Text(tr(entry.value.$1, entry.value.$2)),
                      selected: s.section == entry.key,
                      onSelected: (_) => cubit.change(section: entry.key),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final state in GalleryState.values)
                    ChoiceChip(
                      key: ValueKey('gallery-state-${state.name}'),
                      label: Text(state.name),
                      selected: s.state == state,
                      onSelected: (_) =>
                          cubit.change(sampleState: state, action: ''),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (s.action.isNotEmpty) InvestorNotice(message: s.action),
              Text(
                tr(
                  'Preview (limited to available width)',
                  'معاينة حسب العرض المتاح',
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: s.width),
                  child: SizedBox(
                    width: double.infinity,
                    child: LayoutBuilder(
                      builder: (context, bounds) {
                        final host = MediaQuery.of(context);
                        return MediaQuery(
                          data: host.copyWith(
                            size: Size(bounds.maxWidth, host.size.height),
                          ),
                          child: RepaintBoundary(
                            key: const Key('gallery-preview'),
                            child: ColoredBox(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              child: Builder(
                                builder: (previewContext) =>
                                    _samples(previewContext, cubit),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _samples(BuildContext context, GalleryCubit cubit) {
    final s = settings;
    void action() =>
        cubit.change(action: tr('Preview action only', 'إجراء للمعاينة فقط'));
    final label = tr('Recorded balance', 'الرصيد المسجل');
    final balance = s.demo ? '2500000' : '1250000';
    final balanceDisplay = s.demo ? r'$25,000.00' : r'$12,500.00';
    final reference = s.demo ? 'DEMO-FIXTURE-001' : 'NORMAL-FIXTURE-001';
    final values = [
      ShehnatDisplayValue(label, balanceDisplay, numeric: true),
      ShehnatDisplayValue(
        tr('Recorded refunds', 'المبالغ المستردة'),
        r'$50.01',
        numeric: true,
      ),
    ];
    final empty = ShehnatEmptyState(
      title: tr('No recorded items', 'لا توجد سجلات'),
      action: ShehnatButton(
        label: tr('Retry', 'إعادة المحاولة'),
        onPressed: action,
      ),
    );
    final status = switch (s.state) {
      GalleryState.loading => const InvestorLoading(),
      GalleryState.empty => empty,
      GalleryState.error => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InvestorNotice(
            message: tr(
              'Read failed. Retry the preview.',
              'تعذر التحميل. أعد المحاولة',
            ),
            tone: ShehnatCalloutTone.error,
          ),
          ShehnatButton(
            label: tr('Retry', 'إعادة المحاولة'),
            onPressed: () => cubit.change(sampleState: GalleryState.ready),
          ),
        ],
      ),
      GalleryState.restricted => InvestorKycCard(
        title: tr('Verification required', 'التحقق مطلوب'),
        body: tr('Example access restriction', 'مثال على تقييد الوصول'),
        action: tr('View status', 'عرض الحالة'),
        onPressed: action,
      ),
      GalleryState.disabled => ShehnatButton(
        label: tr('Unavailable', 'غير متاح'),
        onPressed: null,
      ),
      GalleryState.success => InvestorNotice(
        message: tr('Synthetic success state', 'حالة نجاح تجريبية'),
        tone: ShehnatCalloutTone.success,
      ),
      GalleryState.ready => InvestorNotice(message: tr('Ready', 'جاهز')),
    };
    List<Widget> samples = switch (s.section) {
      GallerySection.layout => [
        ShehnatSectionHeader(
          title: tr('Responsive grouping', 'مجموعة متجاوبة'),
        ),
        ShehnatPanel(
          title: tr('Standard panel', 'لوحة قياسية'),
          child: Text(tr('Shared spacing', 'تباعد موحد')),
        ),
        ShehnatPanel(
          title: tr('Signature panel', 'لوحة مميزة'),
          deep: true,
          child: Text(tr('Shared emphasis', 'تمييز موحد')),
        ),
        ShehnatMetricGroup(items: values),
        InvestorCompactPanel(
          title: tr('Compact panel', 'لوحة مختصرة'),
          child: Text(
            tr('Natural height and shared spacing', 'ارتفاع مرن وتباعد موحد'),
          ),
        ),
      ],
      GallerySection.navigation => [
        SizedBox(
          height: 510,
          child: AdaptiveInvestorShell(
            selectedIndex: s.tab,
            onSelected: (i) => cubit.change(tab: i),
            labels: [
              tr('Home', 'الرئيسية'),
              tr('Explore', 'استكشاف'),
              tr('Investments', 'الاستثمارات'),
              tr('Wallet', 'المحفظة'),
              tr('Account', 'الحساب'),
            ],
            body: Center(child: Text(tr('Local destination', 'وجهة تجريبية'))),
          ),
        ),
      ],
      GallerySection.cards => [
        InvestorLedgerKpi(
          label: label,
          cents: balance,
          currency: 'USD',
          signature: true,
          illustration: ShehnatArt.wallet,
        ),
        ShehnatSummaryCard(
          title: tr('Investment summary', 'ملخص الاستثمار'),
          primary: values.first,
          metrics: values.skip(1).toList(),
        ),
        InvestorArtPanel(
          title: tr('Illustrated panel', 'لوحة مصورة'),
          artwork: const InvestorHeroArt(InvestorIllustration.ship, size: 84),
          child: Text(tr('Artwork is decorative only', 'الرسم للتوضيح فقط')),
        ),
        InvestorCompactPanel(
          title: tr('Record', 'سجل'),
          child: ShehnatMetricGroup(items: values),
        ),
        // Home pieces: ruled figure rows, sailing route, funding and activity.
        InvestorCompactPanel(
          title: tr('Home rows', 'صفوف الرئيسية'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              ShehnatMetricGroup(inline: true, items: values),
              OpportunityJourney(
                origin: tr('Kenya', 'كينيا'),
                destination: tr('United Arab Emirates', 'الإمارات'),
                sailing: true,
              ),
              ShehnatFundingProgress(
                basisPoints: s.state == GalleryState.empty ? null : 8400,
                title: tr('Funding open', 'التمويل مفتوح'),
                percentLabel: (percent) => tr('$percent funded', 'ممول $percent'),
                label: tr('Funded', 'الممول'),
                unavailableLabel: tr('Unavailable', 'غير متاح'),
              ),
              ActivityPreviewRow(
                title: tr('Wallet entry posted', 'قيد في المحفظة'),
                time: '1 Jan, 9:00 AM',
                amount: r'$50,000.00',
                onTap: () {},
              ),
            ],
          ),
        ),
      ],
      GallerySection.buttons => [
        for (final variant in ShehnatButtonVariant.values)
          ShehnatButton(
            key: ValueKey('gallery-button-${variant.name}'),
            label: variant.name,
            variant: variant,
            loading: s.state == GalleryState.loading,
            onPressed: s.state == GalleryState.disabled ? null : action,
          ),
        ShehnatQuickAction(
          label: tr('Preview action', 'إجراء تجريبي'),
          icon: Icons.add,
          onPressed: action,
        ),
        ShehnatButton(label: tr('Disabled', 'معطل'), onPressed: null),
      ],
      GallerySection.inputs => [
        ShehnatTextField(
          key: ValueKey(('gallery-name', s.demo)),
          label: tr('Name', 'الاسم'),
          enabled: s.state != GalleryState.disabled,
          onChanged: (_) {},
        ),
        ShehnatTextField(
          key: ValueKey(('gallery-amount', s.demo)),
          label: tr('Amount', 'المبلغ'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          helperText: tr('Synthetic amount only', 'مبلغ تجريبي فقط'),
          enabled: s.state != GalleryState.disabled,
        ),
        ShehnatTextField(
          label: tr('Disabled field', 'حقل معطل'),
          enabled: false,
        ),
        ShehnatTextField(
          label: tr('Read-only field', 'حقل للقراءة فقط'),
          readOnly: true,
        ),
      ],
      GallerySection.financial => [
        InvestorLedgerRow(
          label: tr('Large recorded amount', 'مبلغ مسجل كبير'),
          cents: '9007199254741293',
          currency: 'USD',
        ),
        InvestorLedgerRow(
          label: tr('Recorded zero', 'صفر مسجل'),
          cents: '0',
          currency: 'USD',
        ),
        InvestorLedgerRow(
          label: tr('Recorded loss', 'خسارة مسجلة'),
          cents: '-5001',
          currency: 'USD',
        ),
        ShehnatDetailSection(
          title: tr('Recorded and unavailable values', 'قيم مسجلة وغير متاحة'),
          items: [
            ShehnatDisplayValue(
              tr('Realized profit', 'ربح محقق'),
              r'$50.01',
              numeric: true,
            ),
            ShehnatDisplayValue(
              tr('Expected return', 'عائد متوقع'),
              tr('Unavailable', 'غير متاح'),
            ),
            ShehnatDisplayValue(
              tr('Pending balance', 'رصيد معلق'),
              tr('Not yet recorded', 'لم يسجل بعد'),
            ),
          ],
        ),
        ShehnatFinancialBreakdown(
          title: tr('Exact amounts', 'المبالغ الدقيقة'),
          rows: values,
        ),
        ShehnatTransactionTile(
          title: tr('Recorded credit', 'إيداع مسجل'),
          amount: r'$50.01',
          reference: reference,
        ),
        ShehnatReceiptCard(
          title: tr('Receipt example', 'مثال إيصال'),
          amount: values.first,
          status: const ShehnatStatusChip(status: ShehnatStatus.approved),
          reference: reference,
        ),
        ShehnatButton(
          key: const Key('gallery-review-dialog'),
          label: tr('Preview confirmation dialog', 'معاينة حوار التأكيد'),
          onPressed: () async {
            final confirmed = await showShehnatConfirmation(
              context,
              title: tr('Synthetic review', 'مراجعة تجريبية'),
              summary: tr(
                'Preview only. No transaction occurs.',
                'معاينة فقط. لا توجد معاملة.',
              ),
              cancelLabel: tr('Cancel', 'إلغاء'),
              confirmLabel: tr('Confirm preview', 'تأكيد المعاينة'),
            );
            if (!context.mounted) return;
            cubit.change(
              action: confirmed
                  ? tr('Preview confirmed only', 'تم تأكيد المعاينة فقط')
                  : tr('Preview cancelled', 'تم إلغاء المعاينة'),
            );
          },
        ),
      ],
      GallerySection.shipment => [
        ShehnatShipmentCard(
          reference: reference,
          commodity: tr('Synthetic rice shipment', 'شحنة أرز تجريبية'),
          origin: tr('India', 'الهند'),
          destination: tr('UAE', 'الإمارات'),
          status: ShehnatStatus.inTransit,
          targetAmount: '50,000.00',
          currency: 'USD',
          asOf: '2026-01-01',
          participation: tr('Synthetic fixture', 'بيانات تجريبية'),
          onOpen: action,
        ),
        ShehnatStepper(
          steps: [
            ShehnatMilestone(
              title: tr('Funded', 'تم التمويل'),
              state: ShehnatStepState.done,
            ),
            ShehnatMilestone(
              title: tr('In transit', 'قيد النقل'),
              state: ShehnatStepState.current,
            ),
            ShehnatMilestone(
              title: tr('Delivered', 'تم التسليم'),
              state: ShehnatStepState.upcoming,
            ),
          ],
        ),
        OpportunityCardSurface(
          artwork: const InvestorHeroArt(
            InvestorIllustration.coffee,
            size: 144,
          ),
          details: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ShehnatSectionHeader(
                  title: tr('Coffee — sample', 'قهوة — مثال'),
                ),
                OpportunityJourney(
                  origin: tr('India', 'الهند'),
                  destination: tr('UAE', 'الإمارات'),
                ),
                ShehnatFundingProgress(
                  basisPoints: s.state == GalleryState.empty ? null : 6500,
                  label: tr('Recorded funding', 'التمويل المسجل'),
                  unavailableLabel: tr('Unavailable', 'غير متاح'),
                ),
                OpportunityFigures(
                  items: [
                    (tr('Target', 'الهدف'), r'$50,000'),
                    (tr('Minimum', 'الحد الأدنى'), r'$100'),
                  ],
                ),
                ShehnatButton(
                  label: tr('Preview details', 'معاينة التفاصيل'),
                  onPressed: action,
                ),
              ],
            ),
          ),
        ),
        ShipmentMilestoneTimeline(
          shipment: ShipmentProgress.fromJson({
            'number': 1,
            'name': 'Synthetic shipment',
            'plannedStartDays': 0,
            'stage': 2,
            'milestones': s.state == GalleryState.empty
                ? []
                : [
                    {'stage': 1, 'recordedAt': '2026-01-01T00:00:00Z'},
                    {'stage': 2, 'recordedAt': '2026-01-02T00:00:00Z'},
                  ],
          }),
          labelForStage: (stage) =>
              tr('Recorded stage $stage', 'المرحلة المسجلة $stage'),
          emptyLabel: tr('No milestones recorded', 'لا توجد مراحل مسجلة'),
        ),
      ],
      GallerySection.feedback => [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final status in ShehnatStatus.values)
              ShehnatStatusChip(status: status),
          ],
        ),
        for (final tone in ShehnatCalloutTone.values)
          InvestorNotice(
            lead: tr('Example notice', 'مثال تنبيه'),
            message: tone.name,
            tone: tone,
          ),
        VerificationStepper(
          journey: const KycJourney({KycSection.personal}),
          onSection: (_) => action(),
        ),
        const StatusLine(label: 'Synthetic status', tone: StatusTone.warning),
      ],
      GallerySection.illustrations => [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final art in InvestorIllustration.values)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [InvestorHeroArt(art, size: 100), Text(art.name)],
              ),
            for (final art in ShehnatArt.values)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [ShehnatIllustration(art, size: 64), Text(art.name)],
              ),
          ],
        ),
      ],
      GallerySection.motion => [
        ShehnatButton(
          key: const Key('gallery-replay-motion'),
          label: s.state == GalleryState.success
              ? tr('Replay confirmed preview', 'إعادة عرض التأكيد')
              : tr('Replay entrance', 'إعادة الحركة'),
          onPressed: () => cubit.change(replay: true),
        ),
        Center(
          child: InvestorDecorativeMotion(
            key: ValueKey((s.replay, s.state == GalleryState.success)),
            effect: s.state == GalleryState.success
                ? InvestorMotionEffect.confirmation
                : InvestorMotionEffect.entrance,
            child: InvestorHeroArt(
              s.state == GalleryState.success
                  ? InvestorIllustration.confirmation
                  : InvestorIllustration.ship,
              size: 144,
            ),
          ),
        ),
        Text(
          tr(
            'Decorative only. No looping or delayed controls.',
            'للزينة فقط. لا تكرار أو تأخير للأزرار.',
          ),
        ),
      ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorNotice(
          key: const Key('gallery-fixture-mode'),
          message: s.demo
              ? tr(
                  'Demo presentation fixture • Synthetic only',
                  'عرض الوضع التجريبي • بيانات تجريبية فقط',
                )
              : tr(
                  'Normal presentation fixture • Synthetic only',
                  'عرض الوضع العادي • بيانات تجريبية فقط',
                ),
        ),
        const SizedBox(height: 12),
        status,
        const SizedBox(height: 12),
        for (final sample in samples) ...[sample, const SizedBox(height: 12)],
      ],
    );
  }
}
