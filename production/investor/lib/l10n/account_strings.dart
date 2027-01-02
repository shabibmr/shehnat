
/// Copy used only by the account screens.
mixin AccountStrings {
  String get consentHistoryTitle => 'Accepted legal documents';
  String get consentHistoryFailed => 'Unable to load consent history.';
  String get consentHistoryEmpty => 'No recorded acceptance receipts.';
  String get consentHistoryMoreFailed =>
      'Unable to load more receipts. Retry or refresh.';
  String get consentHistoryLoadMore => 'Load more acceptance receipts';
  String get consentHistoryRefresh => 'Refresh consent history';
  String consentReceiptTitle(String code, String revision) => switch (code) {
    'terms_of_service' || 'terms' => 'Terms of Service',
    'privacy_notice' || 'privacy_policy' || 'privacy' => 'Privacy Policy',
    'investor_terms' => 'Investor Terms',
    'risk_disclosure' => 'Risk Disclosure',
    _ => code.split('_').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' '),
  };
  String consentAccepted(String instant) => 'Accepted $instant';
  String get reviewCommentsTitle => 'Review comments';
  String get reviewCommentsFailed => 'Unable to load review comments.';
  String get reviewCommentsEmpty => 'No shared review comments.';
  String get reviewCommentsMoreFailed =>
      'Unable to load more comments. Retry or refresh.';
  String get reviewCommentsLoadMore => 'Load more review comments';
  String get reviewCommentsRefresh => 'Refresh review comments';
  String get reviewCommentsHide => 'Hide review comments';
  String get commentAuthorYou => 'You';
  String get commentAuthorTeam => 'Review team';
  String get reminderIdExpiresInMonth => 'Your ID expires in 30 days';
  String get reminderIdExpiresInWeek => 'Your ID expires in 7 days';
  String get reminderFundingDateNear =>
      'A deal you invested in reaches its funding date soon';
  String get notificationPromptText =>
      'Get updates about your investments and money.';
  String get notificationPromptAllow => 'Allow';
  String get notificationPromptLater => 'Not now';
  String get notificationSettingsTitle => 'Notifications';
  String get notificationGroupIdentity => 'Identity';
  String get notificationGroupInvestments => 'Investments';
  String get notificationGroupShipments => 'Shipments';
  String get notificationGroupMoney => 'Money';
  String get notificationSystemSettings => 'Device settings';
  String get demoMode => 'Demo Mode';
  String get demoModeDescription => 'Practice with virtual money';
  String get resetDemo => 'Reset demo';
  String get resetDemoWarning =>
      'This deletes all demo data on this device and starts again.';
  String get unableToLoadCurrentLegal =>
      'Unable to load current legal documents.';
  String get requiredLegalDocumentsAreUnavailable =>
      'Legal documents are unavailable, so you cannot submit yet.';
  String get refreshLegalDocuments => 'Refresh legal documents';
  String get selectAPdfJpegOr => 'Select a PDF, JPEG or PNG file up to 5 MB.';
  String get applicationSubmittedAwaitTheReview =>
      'Application submitted. Await the review decision.';
  String get submissionIsNotApprovalRefresh =>
      'Submission is not approval. Refresh verification status for the current decision.';
  String get legalDocumentsUnavailableBlocked =>
      'Legal documents are unavailable, so you cannot submit yet.';
  String get verifyAllDetailsEvidenceAnd =>
      'Verify all details, evidence and accepted revisions before submitting. Submission does not approve your account.';
  String get viewReviewComments => 'View review comments';
  String get verifiedIdentityFieldsAreRead =>
      'Verified identity fields are read-only. Use the authorized verification process to request corrections.';
  String get developmentSignInUseA => 'Enter your access token.';
  String get googleIdentityVerifiedCreateYour =>
      'Your sign-in is verified. Create your investor profile. Identity verification and legal consent will be required before investment.';
  String get noIdentityApplicationHasBeen =>
      'No identity application has been submitted.';
  String get legalDocuments => 'Legal documents';
  String nationality(String value) => 'Nationality: $value';
  String countryOfResidence(String value) => 'Country of residence: $value';
  String identityDocument(String value) => 'Identity document: $value';
  String get reviewYourApplication => 'Review your application';
  String get personalDetails => 'Personal details';
  String statusLabel(String p1) => 'Status: $p1';
  String get startIdentityVerification => 'Start identity verification';
  String get nationalityLabel => 'Nationality';
  String get residenceLabel => 'Country of residence';
  String get identityDocumentType => 'Identity document type';
  String scanned(String p1, String p2) => '$p1: $p2 — scanned';
  String reuse(String p1) => 'Reuse $p1';
  String upload(String p1) => 'Upload $p1';
  String iAcceptRevision(String p1, String p2) => 'I accept $p1';
  String get reviewIdentityVerification => 'Review identity verification';
  String revisionAccepted(String p1, String p2) => '$p1 — accepted';
  String get editApplication => 'Edit application';
  String get submitIdentityVerification => 'Submit identity verification';
  String get refreshVerificationStatus => 'Refresh verification status';
  String get displayName => 'Display name';
  String get editDisplayName => 'Edit display name';
  String get cancel => 'Cancel';
  String get save => 'Save';
  String get sectionIdentity => 'Identity';
  String get sectionContactAndAddress => 'Contact and address';
  String get sectionFinancialBackground => 'Financial background';
  String get sectionAccountInfo => 'Account info';
  String get accountStatus => 'Account status';
  String get preferredLanguage => 'Preferred language';
  String get accountType => 'Account type';
  String get equityAccess => 'Equity access';
  String get eligible => 'Eligible';
  String get notEligible => 'Not eligible';
  String get readOnly => 'Read-only';
  String get displayNameEditHint => 'Press Done or Save to update.';
  String get aboutVerifiedDetails => 'About verified details';
  String get enterADisplayNameOf =>
      'Enter a display name of 1 to 200 characters.';
  String get displayNameUpdated => 'Display name updated.';
  String get enterValidNames => 'Enter valid names.';
  String get registrationCouldNotBeConfirmed =>
      'Registration could not be confirmed. Please retry or sign in again.';
  String get kycJourneyTitle => 'Application preparation';
  String kycJourneyProgress(int count, int total) =>
      '$count of $total preparation sections have the required entries or selections';
  String get kycPersonalSection => 'Personal information';
  String get kycAddressSection => 'Address and residence';
  String get kycFinancialSection => 'Financial background';
  String get kycEvidenceSection => 'Identity and address evidence';
  String get kycLegalSection => 'Current legal documents';
  String get kycReviewSection => 'Review and submit';
  String get kycFieldsEntered => 'Entered';
  String get kycEvidenceSelected => 'Uploaded';
  String get kycLegalSelected => 'Selected';
  String get kycNeedsAttention => 'Needs attention';
  String get kycRecoveryGuide => 'Refresh before trying again.';
  String get kycViewRecordedConsents =>
      'View recorded legal acceptance receipts';
  String get kycHideRecordedConsents =>
      'Hide recorded legal acceptance receipts';
  String get kycBankLater =>
      'Bank details are managed separately, subject to account eligibility.';
  String get kycDocumentInventoryScope => 'Your uploaded documents.';
  String get kycFilterDocuments => 'Filter by document type';
  String get welcomeRisk =>
      'Investment returns are uncertain. Some or all invested capital may be lost.';
  String get authWorking => 'Session check in progress.';
  String get authUnavailable =>
      'Sign-in is not available right now. Contact support.';
  String get authDevelopmentEntry => 'Development sign-in';
  String get authRegistrationUnavailable =>
      'Account creation is not available right now.';
  String get authReturnToWelcome => 'Return to welcome';
  String get registrationLegalContext =>
      'You will verify your identity and accept the legal documents next.';
  String get registrationCheckOutcome => 'Check registration again';
  String get createAccount => 'Create account';
  String get continueWithGoogle => 'Continue with Google';
  String get signInWithGoogle => 'Sign in with Google';
  String get loginReferenceTitle => 'Welcome to SHEHNAT';
  String get loginReferenceSubtitle =>
      'Invest in real trade shipments with transparency and trust.';
  String get createAnAccount => 'Create an account';
  String get welcomeTitle => 'Welcome to Shehnat';
  String get welcomeTerms =>
      'By continuing you agree to our Terms and Privacy Policy.';
  String get secureSignIn => 'Secure sign in';
  String get heroLead => 'Invest together. ';
  String get heroAccent => 'Grow';
  String get heroTail => ' together.';
  String get heroSubtitle =>
      'Halal container-export investments, settled in US dollars.';
  String get stepFund => 'Fund';
  String get stepFundCaption => 'Pick a shipment to back';
  String get stepShip => 'Ship';
  String get stepShipCaption => 'Goods travel to the buyer';
  String get stepEarn => 'Earn';
  String get stepEarnCaption => 'Profit shared on settlement';
  String get accessToken => 'Access token';
  String get continueLabel => 'Continue';
  String get cancelRegistration => 'Cancel registration';
  String get firstName => 'First name';
  String get createInvestorAccount => 'Create investor account';
  String get unableToLoadVerificationStatus =>
      'Unable to load verification status. Sign in again if your session expired.';
  String identityVerification(String p1) => 'Identity verification: $p1';
  String get setUpVerifiedBankAccounts => 'Set up verified bank accounts';
  String get refreshStatus => 'Refresh status';
  String get bankAccounts => 'Bank accounts';
  String get kycDocuments => 'KYC documents';
  String get kycStatus => 'KYC status';
  String get signOut => 'Sign out';
  String get notSubmitted => 'Not submitted';
  String get draft => 'Draft';
  String get submitted => 'Submitted';
  String get underReview => 'Under review';
  String get approved => 'Approved';
  String get withdrawn => 'Withdrawn';
  String get expired => 'Expired';
  String get statusUnavailable => 'Status unavailable';
  String get completeTheIdentityApplicationBefore =>
      'Complete the identity application before submitting.';
  String get correctTheRequestedDetailsAnd =>
      'Correct the requested details and evidence before resubmission.';
  String get applicationReceived =>
      'Your application has been received and is waiting for a reviewer.';
  String get applicationBeingReviewed =>
      'A reviewer is checking your application. No action is needed now.';
  String get applicationWithdrawnContact =>
      'This application was withdrawn. Contact support to start again.';
  String get verificationExpiredContact =>
      'Your identity verification has expired. Contact support to renew it.';
  String get verificationNotStarted =>
      'Verify your identity to add money and invest.';
  String get accountRestricted => 'Account restricted';
  String get accountRestrictedBody =>
      'Your account is restricted, so verification cannot be changed here. Contact support.';
  String get resubmissionIsUnavailableContactSupport =>
      'Your application cannot be resubmitted here. Please contact support for help.';
  String get identityVerificationCompleted =>
      'Identity verification completed.';
  String get noSubmissionActionIsAvailable =>
      'No submission action is available.';
  String checkTheseFields(String fields) => 'Check these fields: $fields.';
  String get useAnInternationalMobileNumber =>
      'Use an international mobile number.';
  String get enterAValidDateOf =>
      'Enter a valid date of birth; applicants must be at least 18.';
  String get selectNationalityAndResidence =>
      'Select nationality and residence.';
  String get lastName => 'Last name';
  String get dateOfBirth => 'Date of birth';
  String get idExpiryDate => 'ID expiry date';
  String get idExpiryDateDdMm => 'ID expiry date (DD-MM-YYYY)';
  String get enterTheIdExpiryDate =>
      'Enter the ID expiry date as DD-MM-YYYY.';
  String get thisIdHasExpired =>
      'This ID has expired. Use an ID that is still valid.';
  String get renewalTitle => 'ID renewal';
  String renewalIdValidUntil(String date) => 'ID valid until $date';
  String get renewalDue =>
      'Renew your ID before it expires to keep investing.';
  String get renewalExpired =>
      'Your ID has expired. Renew it to make new investments. Your current investments, returns and withdrawals continue.';
  String get renewalInReview =>
      'Your renewal is being reviewed. No action is needed now.';
  String get renewalRefused =>
      'Your renewal was not accepted. Correct it and submit again.';
  String get renewalStart => 'Renew your ID';
  String get renewalSubmit => 'Submit renewal';
  String get renewalGuide =>
      'Give the details of your new ID, and upload it with a recent proof of address.';
  String get renewalPrepared =>
      'Shehnat staff added files for you. Check their names, or upload your own instead.';
  String get renewalNeedsBothFiles =>
      'Upload your new ID and a proof of address.';
  String get renewalDateNotLater =>
      'This ID does not last longer than the one we have. Use your new ID.';
  String get renewalUploadFailed =>
      'The file was not uploaded. Try again.';
  String get renewalNotConfirmed =>
      'We could not confirm your renewal. Check the status here before you try again.';
  String get mobileNumber => 'Mobile number';
  String get addressLine => 'Address line 1';
  String get addressLine2 => 'Address line 2';
  String get city => 'City';
  String get region => 'Region';
  String get postalCode => 'Postal code';
  String get occupation => 'Occupation';
  String get sourceOfFunds => 'Source of funds';
  String get identificationNumber => 'Identification number';
  String get unableToLoadOrCreate =>
      'Unable to load or create verification. Refresh before retrying.';
  String get countryNameUnavailable => 'Country name unavailable';
  String get mobile => 'Mobile';
  String get mobileVerification => 'Mobile verification';
  String get notVerified => 'Not verified';
  String get address => 'Address';
  String get yourProfileChangedRefreshAnd =>
      'Your profile changed. Refresh and review the latest details before saving.';
  String get updateCouldNotBeConfirmed =>
      'Update could not be confirmed. Refresh before retrying.';
  String get unableToLoadProfileRefresh =>
      'Unable to load profile. Refresh to retry.';
  String get enterYourDisplayName => 'Enter your display name';
  String get currentVersionsAcceptedOnThe =>
      'You have accepted the current versions.';
  String get acceptanceIsRecordedOnlyWhen =>
      'Acceptance is recorded only when your complete identity verification application is submitted.';
  String get selectAnIdentityDocumentType =>
      'Select an identity document type.';
  String get dateOfBirthDdMm => 'Date of birth (DD-MM-YYYY)';
  String get mobileNumberCountryCode => 'Mobile number (+country code)';
  String get addressLineOptional => 'Address line 2 (optional)';
  String get regionOptional => 'Region (optional)';
  String get postalCodeOptional => 'Postal code (optional)';
  String get passport => 'Passport';
  String get nationalId => 'National ID';
  String get drivingLicence => 'Driving licence';
  String get residencePermit => 'Residence permit';
  String get photoIdentification => 'Photo identification';
  String get proofOfAddress => 'Proof of address';
  String get legalDocumentsChangedRefreshAnd =>
      'Legal documents changed. Refresh and accept the current versions.';
  String get submissionCouldNotBeConfirmed =>
      'Submission could not be confirmed. Refresh application status before retrying.';
  String get uploadWasNotConfirmedRefresh =>
      'Upload was not confirmed. Refresh verification status to recover scanned evidence before retrying.';
  String get signOutCouldNotBe =>
      'Sign-out could not be completed. Retry sign-out before restoring a session.';
  String get signInCredentialIsMissing => 'Sign-in credential is missing.';
  String get googleSignInIsNot => 'Google sign-in is not configured.';
  String get unableToCompleteTheSession =>
      'Sign-in could not be completed. Try again.';
  String get retrySignOut => 'Retry sign-out';
  String get retrySession => 'Retry session';
  String get enterYourFirstName => 'Enter your first name';
  String get loadingVerificationStatus => 'Loading verification status';
  String get verificationStatusUnavailable => 'Verification status unavailable';
  String idTypeLabel(String? type) => switch (type) {
    'passport' => 'Passport',
    'national_id' => 'National ID',
    'drivers_licence' => 'Driving licence',
    'residence_permit' => 'Residence permit',
    _ => type ?? '',
  };
  String get myDocuments => 'My documents';
  String get myDocuments2 => 'My documents';
  String get refreshDocuments => 'Refresh documents';
  String get unableToLoadDocumentsRefresh =>
      'Unable to load documents. Refresh or sign in again.';
  String get showingUpToRecordedDocuments => 'Showing up to 100 documents.';
  String get allCategories => 'All categories';
  String get noMatchingRecordedDocuments => 'No matching recorded documents.';
  String recordedStatus(String a) => 'Recorded status: $a';
  String get application => 'Application';

  String get signInWithEmail => 'Sign in with email';
  String get createAccountWithEmail => 'Create account with email';
  String get emailAddress => 'Email address';
  String get password => 'Password';
  String get confirmPassword => 'Confirm password';
  String get showPassword => 'Show password';
  String get hidePassword => 'Hide password';
  String get signIn => 'Sign in';
  String get forgotPassword => 'Forgot password?';
  String get resetPassword => 'Reset your password';
  String get resetPasswordGuide =>
      'Enter your email address and we will send a link to set a new password.';
  String get sendResetLink => 'Send reset link';

  /// Shown for every address, so it never reveals whether an account exists.
  String get resetLinkSent =>
      'If an account uses this email address, a reset link is on its way. Check your inbox and spam folder.';
  String get backToSignIn => 'Back to sign in';
  String get otherSignInOptions => 'Other sign-in options';
  String get enterYourEmail => 'Enter a valid email address';
  String get enterYourPassword => 'Enter your password';
  String get chooseAPassword => 'Choose a password';
  String get passwordsDoNotMatch => 'The passwords do not match';
  String get confirmYourEmail => 'Confirm your email';
  String confirmYourEmailBody(String email) =>
      'Open the confirmation link sent to $email, then return here.';
  String get iConfirmedMyEmail => 'I have confirmed my email';
  String get resendConfirmation => 'Send the email again';
  String get useAnotherAccount => 'Use another account';
  String get confirmationSentAgain =>
      'Confirmation email sent. Check your inbox and spam folder.';
  String get confirmationNotSent =>
      'The confirmation email could not be sent. Send it again.';
  String get emailStillUnconfirmed =>
      'This email address is not confirmed yet. Open the link in the email, then try again.';
  String get signInEnded => 'This sign-in is no longer valid. Sign in again.';

  /// Keyed by the domain reason name; an unknown reason stays generic.
  String signInFailure(String reason) => switch (reason) {
    'wrongCredentials' =>
      'The email or password is not correct. Try again or reset your password.',
    'invalidEmail' => 'Enter a valid email address.',
    'weakPassword' => 'Choose a longer, stronger password.',
    'emailNotAccepted' =>
      'An account could not be created with this email. Sign in or reset your password instead.',
    'emailUnconfirmed' =>
      'Your email address is not confirmed. Confirm it, then sign in again.',
    'accountDisabled' => 'This account is not active. Contact support.',
    'notInvestorAccount' =>
      'This login is not an investor account. Sign in with another account.',
    'otherMethod' =>
      'This email uses a different sign-in method. Choose that method instead.',
    'methodUnavailable' =>
      'This sign-in method is not available right now. Use another method.',
    'popupBlocked' =>
      'Your browser blocked the sign-in window. Allow pop-ups, then try again.',
    'tooManyAttempts' => 'Too many attempts. Wait a few minutes, then try again.',
    'connection' =>
      'Shehnat could not be reached. Check your connection and try again.',
    _ => unableToCompleteTheSession,
  };

  String get kycStepContinue => 'Continue';
  String get kycStepEdit => 'Edit';
  String get kycStepOpen => 'Open';
  String get kycStepReady => 'Ready to review';
  String get kycStepWaiting => 'Complete the steps above first';
  String kycNextStep(String step) => 'Next: $step';


  String get uploadedDocuments => 'Uploaded documents';
  String get uploadedDocumentsScope =>
      'This list shows the status of each file you uploaded. Files do not open from here.';
  String get legalAndAgreements => 'Legal and agreements';
  String get viewTermsAndPrivacy => 'View terms and privacy notice';
  String get hideTermsAndPrivacy => 'Hide terms and privacy notice';
  String get receiptsAndStatements => 'Receipts and statements';
  String get openWalletStatement => 'Wallet statement';
  String get openInvestmentReceipts => 'Investment receipts';
  String get openSettlementStatement => 'Settlement statement';
  String get investmentAgreements => 'Investment agreements';
  String get investmentAgreementsMissing =>
      'Separate agreement files are not available in the app yet. The terms you accepted are listed under recorded acceptance receipts.';
  String get settingsAppearance => 'Appearance';
  String get settingsThemeMode => 'Theme';
  String get settingsThemeLight => 'Light';
  String get settingsThemeDark => 'Dark';
  String get settingsPrivacy => 'Privacy';
  String get settingsHideBalanceByDefault => 'Hide balance by default';
  String get settingsHideBalanceDescription =>
      'Mask wallet and Home balances when you open the app.';
  String get accountReportsSection => 'Reports and statements';
  String get accountStatement => 'Account Statement';
  String get periodFrom => 'From';
  String get periodTo => 'To';
  String get statementDate => 'Date';
  String get statementDescription => 'Description';
  String get statementShipment => 'Shipment';
  String get statementProfitLoss => 'Profit / Loss';
  String get statementReceived => 'Received';
  String get totalAdded => 'Total Added';
  String get totalGains => 'Total Gains';
  String profitAndLossPeriod(String from, String to) => '$from to $to';
  String get lessCapitalInvested => 'Less capital invested';
  String get returnOnCapital => 'Return on capital';
  String get byMonth => 'By month';
  String get totalLosses => 'Total Losses';
  String get totalProfit => 'Total Profit';
  String get totalReceived => 'Total Received';
  String get statementResult => 'Gain / Loss';
  String get totalWithdrawn => 'Total Withdrawn';
  String get myTrades => 'My Trades';
  String get gainsAndLossesReport => 'Gains & Losses Report';
  String get profitAndLossStatement => 'Profit & Loss Account Statement';
  String get allocationCountLabel => 'Posted settlements';
  String get netProfitOrLossLabel => 'Net profit or loss';
  String get noTradesRecorded => 'No trades recorded yet.';
  String get openPostedBreakdown => 'View Gains & Losses Report';
  String get openProfitAndLossStatement => 'View Profit & Loss Statement';
  String get reportNoMatchingRows => 'No settlements in this period.';
  String get reportExportUnavailable =>
      'Date-filtered and CSV/PDF exports are available for Account statement only.';
}
