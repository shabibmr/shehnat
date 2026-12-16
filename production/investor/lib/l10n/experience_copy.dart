/// Investor-owned English copy for the new local learning and preference UI.
/// Arabic is deliberately not registered or advertised until approved. Existing
/// shared InvestorStrings remains unchanged; this is a bounded extraction.
abstract final class ExperienceCopy {
  static const learningCentre = 'Learning centre';
  static const educationScope = 'Local educational material, not advice or a financial forecast.';
  static const findTopic = 'Find a learning topic';
  static const browseTopics = 'Browse all topics';
  static const allTopics = 'All topics';
  static const topicIdentity = 'Verification';
  static const topicWallet = 'Wallet';
  static const topicContributions = 'Contributions';
  static const topicShipments = 'Shipments';
  static const topicSettlements = 'Settlements';
  static const topicDemo = 'Demo';
  static const noReviewed = 'No reviewed articles match this view.';
  static String reviewedArticleCount(int count) =>
      count == 1 ? '1 reviewed article' : '$count reviewed articles';
  static const articleRead = 'Read';
  static const articleNotRead = 'Not marked as read';
  static const markArticle = 'Mark article as read';
  static const relatedScreen = 'Open related screen';
  static const resetLearning = 'Reset learning progress';
  static const guideTitle = 'SHEHNAT Guide';
  static const signIn = 'Sign in to continue.';
  static const guidePurpose = 'Read reviewed local learning material. No financial advice or predictions.';
  static const firstTrade = 'Your first trade';
  static const closePractice = 'Close practice guide';
  static const practiceTitle = 'Your first trade — pretend money';
  static const practiceScope = 'Practice only. Use the existing demo Explore, contribution and Investments screens. This guide observes the synthetic engine; it does not execute a trade.';
  static const recorded = 'Recorded in this demo';
  static const notRecorded = 'Not recorded yet';
  static const demoContribution = 'Demo contribution recorded';
  static const demoFunding = 'Demo funding recorded';
  static const demoMilestones = 'Demo shipment milestones recorded';
  static const demoSettlement = 'Demo settlement allocation recorded';
  static const viewPractice = 'Return to Investments to view the recorded demo trade. Progress depends on mock events, not a promised timetable.';
  static const startPractice = 'Return to Explore to choose a demo listing and review a pretend contribution.';
  static const calculator = 'Hypothetical net-rate calculator';
  static const calculatorScope = 'Synthetic arithmetic only. Not a settlement quote, forecast, recommendation or calculation of service fees. The current demo engine generates profitable examples; loss, zero return and delay are explained here, not simulated as actual engine outcomes.';
  static const hypotheticalAmount = 'Hypothetical amount (USD)';
  static const illustrativeRate = 'Illustrative net rate (%)';
  static const calculatorBounds = 'Enter an amount above zero up to USD 1,000,000 and a rate from −100% to 100%, with at most two decimal places.';
  static const hypotheticalChange = 'Hypothetical change';
  static const hypotheticalTotal = 'Hypothetical total';
  static const rounding = 'Illustrations round to the nearest cent, with half cents away from zero. A delay changes timing and does not by itself determine gain or loss.';
  static const appearance = 'Appearance and language';
  static const mintAppearance = 'Mint appearance';
  static const mint = 'Mint';
  static const light = 'Light';
  static const reduceMotion = 'Reduce motion';
  static const language = 'Language';
  static const english = 'English';
  static const appearanceScope = 'Appearance and motion are local display preferences. English is the currently supported language.';
  static const showIdentity = 'Show identity details';
  static const hideIdentity = 'Hide identity details';
  static const identityHidden = 'Identity details hidden in this view.';
  static const notProvided = 'Not provided';
  static String recordedStages(List<int> stages) => 'Recorded shipment stages: ${stages.join(', ')}';
  static String rateExample(String rate) => '$rate% example';
}
