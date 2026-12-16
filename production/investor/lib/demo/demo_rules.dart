/// Every tunable number of the instant demo.
const demoDealInterval = Duration(minutes: 2);
const demoStepMinMs = 5000, demoStepMaxMs = 10000;

/// Other investors arrive more slowly until you have invested in a deal.
const demoOpenStepMinMs = 45000, demoOpenStepMaxMs = 90000;
const demoMaxCatchUpDeals = 10;
const demoKeptCompletedDeals = 50;
const demoKeptNotices = 200;
const demoOpeningBalanceCents = 5000000;
const demoMinimumCents = 10000; // USD 100 on every deal
const demoInvestorShareMinPct = 25, demoInvestorShareMaxPct = 40;
const demoBrokerDepositMinPct = 20, demoBrokerDepositMaxPct = 30;
const demoStartDeals = 4;
const demoLastStage = 6;
const demoWithdrawalLimitCents = 1000000000;
const demoAccountId = 'demo-investor';

const demoCategories = <String, String>{
  '00000000-0000-7000-9000-000000000001': 'Rice and grains',
  '00000000-0000-7000-9000-000000000002': 'Spices',
  '00000000-0000-7000-9000-000000000003': 'Coffee and tea',
  '00000000-0000-7000-9000-000000000004': 'Edible oils and nuts',
  '00000000-0000-7000-9000-000000000005': 'Fruit and dates',
  '00000000-0000-7000-9000-000000000006': 'Pulses and processed foods',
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

/// Fictional cost assumptions, anchored where available to APEDA March 2026
/// rice export prices and World Bank June 2026 Pink Sheet commodity prices.
/// Handling is a synthetic bundled freight/packing/insurance allowance, not a quote.
/// One funding opportunity can contain multiple container lots.
const demoFoodLots = <List<({String name, int originIndex, int dollarsPerTonne,
  int tonnesPerLot, int handlingDollars})>>[
  [
    (name: 'Basmati rice', originIndex: 1, dollarsPerTonne: 1075, tonnesPerLot: 24, handlingDollars: 2600),
    (name: 'Sona masoori rice', originIndex: 1, dollarsPerTonne: 700, tonnesPerLot: 24, handlingDollars: 2300),
    (name: 'Vietnamese jasmine rice', originIndex: 2, dollarsPerTonne: 650, tonnesPerLot: 24, handlingDollars: 2400),
  ],
  [
    (name: 'Cardamom', originIndex: 1, dollarsPerTonne: 18000, tonnesPerLot: 8, handlingDollars: 3200),
    (name: 'Black pepper', originIndex: 2, dollarsPerTonne: 6500, tonnesPerLot: 18, handlingDollars: 3200),
    (name: 'Turmeric', originIndex: 1, dollarsPerTonne: 2200, tonnesPerLot: 20, handlingDollars: 2600),
  ],
  [
    (name: 'Arabica coffee beans', originIndex: 7, dollarsPerTonne: 7000, tonnesPerLot: 19, handlingDollars: 3200),
    (name: 'Robusta coffee beans', originIndex: 2, dollarsPerTonne: 3700, tonnesPerLot: 19, handlingDollars: 2900),
    (name: 'Black tea', originIndex: 3, dollarsPerTonne: 2300, tonnesPerLot: 18, handlingDollars: 2700),
  ],
  [
    (name: 'Coconut oil', originIndex: 8, dollarsPerTonne: 2240, tonnesPerLot: 20, handlingDollars: 2700),
    (name: 'Palm cooking oil', originIndex: 8, dollarsPerTonne: 1140, tonnesPerLot: 22, handlingDollars: 2500),
    (name: 'Shelled groundnuts', originIndex: 1, dollarsPerTonne: 1250, tonnesPerLot: 22, handlingDollars: 2500),
  ],
  [
    (name: 'Medjool dates', originIndex: 4, dollarsPerTonne: 4200, tonnesPerLot: 18, handlingDollars: 4200),
    (name: 'Fresh mangoes', originIndex: 1, dollarsPerTonne: 1750, tonnesPerLot: 20, handlingDollars: 5200),
    (name: 'Dried figs', originIndex: 6, dollarsPerTonne: 4800, tonnesPerLot: 18, handlingDollars: 3000),
  ],
  [
    (name: 'Chickpeas', originIndex: 6, dollarsPerTonne: 1100, tonnesPerLot: 24, handlingDollars: 2500),
    (name: 'Red lentils', originIndex: 6, dollarsPerTonne: 980, tonnesPerLot: 24, handlingDollars: 2500),
    (name: 'Refined sugar', originIndex: 7, dollarsPerTonne: 400, tonnesPerLot: 24, handlingDollars: 2400),
  ],
];
const demoMinShipmentDollars = 40000;
const demoMaxShipmentDollars = 300000;
