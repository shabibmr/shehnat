/// Every tunable number of the instant demo.
const demoDealInterval = Duration(minutes: 2);
const demoStepMinMs = 5000, demoStepMaxMs = 10000;
const demoMaxCatchUpDeals = 10;
const demoKeptCompletedDeals = 50;
const demoKeptNotices = 200;
const demoOpeningBalanceCents = 5000000;
const demoStartDeals = 4;
const demoLastStage = 6;
const demoWithdrawalLimitCents = 1000000000;
const demoAccountId = 'demo-investor';

const demoCategories = <String, String>{
  '00000000-0000-7000-9000-000000000001': 'Rice and grains',
  '00000000-0000-7000-9000-000000000002': 'Spices',
  '00000000-0000-7000-9000-000000000003': 'Textiles',
  '00000000-0000-7000-9000-000000000004': 'Building materials',
  '00000000-0000-7000-9000-000000000005': 'Fruit and dates',
  '00000000-0000-7000-9000-000000000006': 'Machinery parts',
};

/// Fictional sample only; never includes a blocked country.
const demoCountries = <String, String>{
  '00000000-0000-7000-a000-000000000001': 'United Arab Emirates',
  '00000000-0000-7000-a000-000000000002': 'India',
  '00000000-0000-7000-a000-000000000003': 'Vietnam',
  '00000000-0000-7000-a000-000000000004': 'Kenya',
  '00000000-0000-7000-a000-000000000005': 'Saudi Arabia',
  '00000000-0000-7000-a000-000000000006': 'Egypt',
  '00000000-0000-7000-a000-000000000007': 'Turkey',
  '00000000-0000-7000-a000-000000000008': 'Brazil',
  '00000000-0000-7000-a000-000000000009': 'Malaysia',
  '00000000-0000-7000-a000-000000000010': 'United Kingdom',
};

const demoGoods = <List<String>>[
  ['Basmati rice', 'Sona masoori rice', 'Wheat flour'],
  ['Cardamom', 'Black pepper', 'Turmeric'],
  ['Cotton fabric', 'Bath towels', 'Work uniforms'],
  ['Ceramic tiles', 'Marble slabs', 'Steel rebar'],
  ['Medjool dates', 'Mangoes', 'Dried figs'],
  ['Pump spares', 'Conveyor belts', 'Bearings'],
];
