# Shehnat Investor App

## Navigation & Screen Specification

**Version:** 1.0  
**Status:** Product specification. See the [current runtime routes](../../production/investor/docs/NAVIGATION.md) and [delivery roadmap](../../production/investor/TASKS.md) for implementation status.
**Scope:** Investor Module and Equity Investor features  
**Platform:** Mobile application (iOS and Android)

---

## 1. Purpose and scope

This document defines the investor-facing navigation, screen inventory, account types, registration and KYC workflow, access rules, and implementation considerations for the Shehnat Investor App.

The application supports three investor types:

1. **Regular** – standard registered investor.
2. **Equity** – investor with approved equity-investor privileges.
3. **Demo** – user operating in a simulated demonstration environment.

The application is a single app. Account type and permissions determine which features and financial capabilities are available.

### Out of scope

- Deal Broker module and broker workflows.
- Corporate investor registration in Version 1.
- Administrative back-office screens. Administration is referenced only where its approval is required.

---

## 2. Confirmed product decisions

| Area | Decision |
|---|---|
| Investor registration | Individual investors only |
| KYC verification | Manual document submission and administrative review |
| Equity activation | Shehnat Administration approval |
| Application structure | One unified Investor App |
| Investor types | Regular, Equity, Demo |
| Equity privileges | Regular investor features plus Treasury and Equity features |
| Demo environment | Simulated data and transactions; no real-money movement |

Corporate investor registration is excluded from Version 1.

---

## 3. Investor types

### 3.1 Regular

A standard registered investor who has completed the required registration and KYC process and has been activated.

Access includes:
- Investor dashboard.
- Investment opportunities and shipment information.
- Real investment participation, subject to applicable eligibility and funding rules.
- My Investments.
- Personal wallet and permitted financial transactions.
- Investor statements and account features.

### 3.2 Equity

An investor whose equity participation has been separately reviewed and approved by Shehnat Administration.

Access includes:
- All Regular investor features.
- Equity capital information.
- Treasury overview and Treasury investments.
- Treasury profit statements and distributions.
- Equity documents and account statements.

**Important:** Completing regular investor KYC does not automatically grant Equity status. Equity status is activated only after the applicable equity agreement, contribution checks and administrative approval.

### 3.3 Demo

A demonstration or trial account that allows users to explore the application using simulated data.

Access includes:
- Demo dashboard and sample portfolio.
- Shipment opportunities using demo data.
- Simulated investment participation.
- Demo investment history.
- Virtual wallet balance and simulated transactions.
- Demo views of Treasury and Equity features, where enabled for the demo experience.

Restrictions:
- No real deposits.
- No real withdrawals.
- No actual shipment funding.
- No real profit distributions.
- Demo transactions and balances must never be mixed with production financial records.
- Clearly label simulated balances, investments, returns and transactions as **Demo** or **Simulated**.

Demo access is controlled separately from KYC approval. A Demo account must not gain real-money capabilities merely by completing a demo flow.

---

## 4. Overall navigation and onboarding flow

```mermaid
flowchart TD
    A[Splash Screen] --> B[Welcome Screen]
    B --> C{Choose action}
    C -->|Existing user| D[Login]
    D --> E[Authentication / OTP]
    E --> F{Account state}
    F -->|Registration incomplete| G[Continue Registration]
    F -->|KYC pending| H[KYC Status]
    F -->|KYC rejected| I[Correct and Resubmit]
    F -->|Active| J[Investor Dashboard]
    C -->|New individual investor| K[Individual Registration]
    K --> L[Personal Information]
    L --> M[Identity Verification]
    M --> N[KYC Document Upload]
    N --> O[Address Verification]
    O --> P[Financial Information]
    P --> Q[Bank Account Details]
    Q --> R[Investor Terms]
    R --> S[Digital Agreement]
    S --> T[Review and Submit]
    T --> U[Submission Confirmation]
    U --> H
    H -->|Approved and activated| J
    H -->|Rejected| I
    J --> V{Investor type}
    V -->|Regular| W[Regular Features]
    V -->|Equity| X[Regular + Equity Features]
    V -->|Demo| Y[Simulated Demo Features]
```

### Existing-user routing

After authentication, the app should route the user according to the authoritative account state:

- Registration incomplete: resume the unfinished registration step.
- KYC pending: show KYC status and permitted profile functions.
- KYC rejected: show rejection reason and required corrections.
- KYC approved but not activated: show the applicable activation status.
- Active: open the investor dashboard.
- Suspended: restrict access and show the relevant support or account-status information.

Demo users are routed to the demo experience and remain restricted to simulated operations.

---

## 5. Module 1 – Splash and Authentication

| Screen ID | Screen | Purpose |
|---|---|---|
| AUTH-01 | Splash Screen | Display Shehnat branding and transition into the app |
| AUTH-02 | Welcome Screen | Offer Login and Create Account |
| AUTH-03 | Login | Authenticate using registered mobile/email and password |
| AUTH-04 | OTP Verification | Verify the registered contact where required |
| AUTH-05 | Forgot Password | Start password recovery |
| AUTH-06 | PIN and Biometric Setup | Configure transaction PIN and optional biometrics |

### AUTH-01 – Splash Screen

- Display the Shehnat logo.
- Use a polished logo entrance and page transition.
- Check the existing session and route the user appropriately.
- Do not require user interaction.

Suggested animation sequence:
1. Background appears.
2. Logo fades in and scales slightly.
3. Tagline appears.
4. Transition to the appropriate next screen.

### AUTH-02 – Welcome Screen

Elements:
- Shehnat logo and brand presentation.
- Welcome headline and short description.
- Login action.
- Create Account action.
- Terms and Privacy links.

Navigation:
- Login → AUTH-03.
- Create Account → REG-01.

### AUTH-03 – Login

Elements:
- Mobile number or email.
- Password.
- Remember me, if supported.
- Forgot password.
- Login action.
- Biometric login when previously configured.

Successful authentication proceeds through any required verification and then to account-state routing.

### AUTH-04 – OTP Verification

Elements:
- Masked registered mobile number or email.
- OTP input.
- Resend OTP action and countdown.
- Verify action.
- Clear error and expiry states.

### AUTH-05 – Forgot Password

Recovery flow:
1. Enter registered mobile number or email.
2. Request verification code.
3. Verify OTP.
4. Set and confirm a new password.
5. Return to Login.

### AUTH-06 – PIN and Biometric Setup

- Create and confirm a transaction PIN.
- Offer fingerprint or Face ID where supported.
- Allow setup to be skipped if the product policy permits.
- Do not treat biometric authentication as a replacement for server-side authorization.

---

## 6. Module 2 – Individual Investor Registration and KYC

Registration is for individual investors only. Use a guided, step-based process with progress indication, save-and-resume support, validation, and a review step.

| Screen ID | Screen | Main information |
|---|---|---|
| REG-01 | Individual Investor Registration | Basic account registration |
| REG-02 | Personal Information | Legal name, date of birth, nationality and residence |
| REG-03 | Identity Verification | Identity document type and details |
| REG-04 | KYC Document Upload | Upload required identity and supporting documents |
| REG-05 | Address Verification | Residential address and proof |
| REG-06 | Financial Information | Employment, occupation, income and source of funds |
| REG-07 | Bank Account Details | Investor bank and beneficiary details |
| REG-08 | Investor Terms and Conditions | Review and accept applicable terms |
| REG-09 | Digital Agreement | Review and sign/accept the investor agreement |
| REG-10 | Review and Submit | Review all information before submission |
| REG-11 | Submission Confirmation | Confirm successful submission and reference |
| REG-12 | KYC Status | Show manual verification status and required action |

### REG-01 – Individual Investor Registration

Collect:
- First name.
- Last name.
- Email address.
- Mobile number.
- Country of residence.
- Password.
- Confirm password.

Corporate registration is not part of this version.

### REG-02 – Personal Information

Collect:
- Full legal name.
- Date of birth.
- Gender, where required.
- Nationality.
- Country of residence.
- Residential address.

### REG-03 – Identity Verification

Allow the investor to select an accepted identity document, such as:
- Passport.
- Emirates ID.
- Other government-issued identification, if supported by policy.

Collect the applicable document details:
- Document number.
- Issue date, if applicable.
- Expiry date, if applicable.
- Issuing country.

The accepted document types and mandatory fields must be configurable according to Shehnat's KYC policy and the investor's jurisdiction.

### REG-04 – KYC Document Upload

Provide upload controls and document status for:
- Passport copy.
- Emirates ID, front and back where applicable.
- Proof of address.
- Additional supporting documents when requested.

Show upload progress, file validation, replacement options and review status.

### REG-05 – Address Verification

Collect:
- Country.
- State or province.
- City.
- Street and address.
- Postal code, where applicable.
- Proof-of-address document.

### REG-06 – Financial Information

Collect the information required by Shehnat policy, such as:
- Employment status.
- Occupation.
- Employer or business name, where applicable.
- Source of funds.
- Annual income range.
- Investment experience.

### REG-07 – Bank Account Details

Collect:
- Account holder name.
- Bank name.
- Bank country.
- IBAN, where applicable.
- SWIFT/BIC code, where applicable.
- Account number, where applicable.

Allow additional bank accounts to be managed later through the Bank Accounts feature. Validate bank details according to the selected country.

### REG-08 – Investor Terms and Conditions

- Present the applicable Shehnat Investor Terms and Policies.
- Require explicit acceptance.
- Record the accepted document version and acceptance timestamp.
- Provide access to the terms for later reference.

### REG-09 – Digital Agreement

- Present the investor agreement.
- Show the investor's relevant details.
- Capture the required digital signature or acceptance.
- Record agreement version, timestamp and evidence of acceptance.

### REG-10 – Review and Submit

- Present a consolidated review of all registration information.
- Allow the investor to return to and edit individual sections.
- Identify missing or invalid information.
- Require final confirmation before submission.

### REG-11 – Submission Confirmation

Display:
- Registration reference.
- Submission date.
- Submission acknowledgement.
- Current review status.
- Next steps.

### REG-12 – KYC Status

The KYC workflow is manual and requires administrative review.

| Status | Meaning | Investor action |
|---|---|---|
| Pending | Submitted and awaiting review | Wait; view status |
| Under Review | Administration is reviewing the submission | Respond to requests if any |
| Action Required | Additional or corrected information is needed | Update and resubmit requested items |
| Approved | KYC has been approved | Continue to account activation, if required |
| Rejected | Submission has been rejected | Review reason and follow the permitted resubmission or support process |

The app must show the reason and requested corrections when action is required or a submission is rejected. Do not imply that approval is automatic.

---

## 7. Manual KYC and account activation

```mermaid
flowchart TD
    A[Investor submits registration] --> B[Submission received]
    B --> C[Admin manual review]
    C --> D{Review result}
    D -->|More information needed| E[Action Required]
    E --> F[Investor updates documents]
    F --> C
    D -->|Rejected| G[Show rejection reason]
    D -->|Approved| H[KYC Approved]
    H --> I{Account activation checks}
    I -->|Not activated| J[Activation Pending]
    I -->|Activated| K[Investor Dashboard]
```

KYC approval and account activation should be represented as distinct states if Shehnat's operational process requires a separate activation step.

---

## 8. Investor Dashboard

| Screen ID | Screen | Purpose |
|---|---|---|
| DASH-01 | Investor Dashboard | Main investor landing page |
| DASH-02 | Portfolio Overview | Total portfolio summary |
| DASH-03 | Investment Performance | Investment and return performance |
| DASH-04 | Active Investments | Currently active investments |
| DASH-05 | Completed Investments | Completed investments |
| DASH-06 | Upcoming Settlements | Expected settlements |
| DASH-07 | Recent Activities | Latest account and financial activity |

Suggested dashboard information:
- Total wallet balance.
- Total invested capital.
- Active investments.
- Expected profits.
- Realized profits.
- Available shipment opportunities.
- Recent transactions.

Dashboard values must be sourced from the correct account environment. Demo users must see simulated values clearly labelled as Demo.

---

## 9. Investment Opportunities and Shipments

| Screen ID | Screen | Purpose |
|---|---|---|
| SHP-01 | Investment Opportunities | Browse available shipments |
| SHP-02 | Opportunity Filters | Filter opportunities |
| SHP-03 | Shipment Details | Full shipment information |
| SHP-04 | Commodity Details | Product and quantity information |
| SHP-05 | Buyer and Seller Information | Trade counterparty information |
| SHP-06 | Shipment Route | Origin and destination |
| SHP-07 | Logistics Information | Freight, containers and milestones |
| SHP-08 | Investment Structure | Capital requirement and profit-sharing |
| SHP-09 | Risk and Compliance Information | Relevant risk and compliance information |
| SHP-10 | Shipment Documents | Supporting documents |
| SHP-11 | Investment Participation | Enter participation amount |
| SHP-12 | Investment Allocation | Show available capital and allocation |
| SHP-13 | Investment Review | Review participation details |
| SHP-14 | Investment Confirmation | Confirm participation |
| SHP-15 | Participation Success | Show confirmation and reference |

Participation rules, minimum contributions, allocation limits and eligibility must be enforced by the backend. Demo participation must use simulated records and must not create real shipment funding.

---

## 10. My Investments

| Screen ID | Screen | Purpose |
|---|---|---|
| INV-01 | My Investments | List all investor investments |
| INV-02 | Investment Details | Individual investment information |
| INV-03 | Investment Timeline | Shipment and investment progress |
| INV-04 | Financial Summary | Capital, charges and profit summary |
| INV-05 | Investment Documents | Agreements and shipment documents |
| INV-06 | Profit Statement | Investment profit calculation |
| INV-07 | Settlement Details | Final settlement calculation |
| INV-08 | Settlement History | Previous settlements |

Demo users must see demo investment records and simulated results only.

---

## 11. Wallet and Financial Transactions

| Screen ID | Screen | Purpose |
|---|---|---|
| WAL-01 | Wallet Dashboard | Available wallet balance |
| WAL-02 | Add Funds | Initiate a deposit |
| WAL-03 | Deposit Instructions | Show payment instructions |
| WAL-04 | Deposit Confirmation | Submit payment confirmation or proof |
| WAL-05 | Withdrawal Request | Request withdrawal |
| WAL-06 | Withdrawal Confirmation | Review withdrawal request |
| WAL-07 | Wallet Transactions | List wallet transactions |
| WAL-08 | Transaction Details | Individual transaction details |
| WAL-09 | Transaction Receipt | Download or share receipt |
| WAL-10 | Wallet Statement | Period-based statement |
| WAL-11 | Bank Accounts | Manage beneficiary accounts |

### Wallet environment rules

**Regular and Equity accounts**
- Real-money operations are available only where the account, transaction and applicable controls permit them.
- Deposits, withdrawals and transfers must be validated and recorded by backend financial services.

**Demo accounts**
- Use a virtual balance.
- Simulate deposits, withdrawals and investment funding only within the demo environment, if those interactions are offered.
- Do not connect simulated operations to payment rails or production financial ledgers.
- Clearly label all demo transactions and statements.

---

## 12. Equity Investor Module

Equity features are additional capabilities within the same Investor App. They are enabled only after administrative approval.

| Screen ID | Screen | Purpose |
|---|---|---|
| EQ-01 | Equity Investor Dashboard | Equity-specific financial overview |
| EQ-02 | My Equity Capital | Total equity capital |
| EQ-03 | Capital Contribution | Additional capital contributions |
| EQ-04 | Treasury Overview | Treasury financial position |
| EQ-05 | Treasury Investments | Treasury-funded shipments |
| EQ-06 | Treasury Investment Details | Individual Treasury investment |
| EQ-07 | Treasury Profit Statement | Treasury profit calculation |
| EQ-08 | Equity Profit Distribution | Investor's share of Treasury profits |
| EQ-09 | Profit Distribution History | Historical distributions |
| EQ-10 | Company Information | Shehnat company information |
| EQ-11 | Equity Documents | Equity agreements and certificates |
| EQ-12 | Equity Account Statement | Capital and profit ledger |

### Previously established Treasury profit-sharing rules

The following business rules were established in the prior Shehnat discussions and must be reflected consistently in the relevant screens:

- Equity Investor capital contributes to Treasury and Company Capital.
- Equity Investor funds are available in their wallet.
- For the specified Treasury-funded shipment participation, the regular 20% minimum contribution requirement does not apply.
- 75% of Treasury profits are allocated to Equity Investors.
- 25% of Treasury profits are retained by Treasury.

The precise allocation method among individual Equity Investors, treatment of contributions and withdrawals, calculation period, rounding, and accounting entries must be defined in the financial rules before implementation. Do not assume an allocation formula that has not been approved.

### Equity activation workflow

```mermaid
flowchart TD
    A[Regular Investor Account] --> B[Equity agreement and contribution process]
    B --> C[Supporting documents submitted]
    C --> D[Shehnat Administration review]
    D --> E{Approved?}
    E -->|No| F[Pending, rejected or action required]
    E -->|Yes| G[Equity status activated]
    G --> H[Enable Equity and Treasury permissions]
    H --> I[Equity features appear in Investor App]
```

Administrative approval must be recorded with an authorized actor, timestamp and relevant supporting evidence. The app must not allow the investor to grant Equity status to themselves.

---

## 13. Navigation structure

Recommended primary bottom navigation:

| Destination | Purpose |
|---|---|
| Home | Investor dashboard |
| Shipments | Investment opportunities |
| Portfolio | My Investments and performance |
| Wallet | Wallet and financial transactions |
| Profile | Personal details, KYC, security and support |

Equity users see Treasury and Equity features within the relevant Portfolio and account sections. The app may also expose a dedicated Equity entry point if the final UI design requires it.

Demo users use the same navigation structure where appropriate, but all financial data and operations remain simulated.

---

## 14. Account state and access rules

| Account state | Access |
|---|---|
| Not registered | Welcome and registration |
| Registration incomplete | Resume registration |
| KYC pending | KYC status and permitted profile functions |
| KYC under review | Status and permitted responses |
| KYC action required | Correct and resubmit requested information |
| KYC rejected | Rejection details and permitted next steps |
| KYC approved, not activated | Activation status and permitted functions |
| Active Regular | Regular investor features |
| Active Equity | Regular and Equity features |
| Demo | Demo environment only |
| Suspended | Restricted access and support information |

Account state and investor type are separate concepts. For example, an account may have an investor type of Equity but must not receive Equity permissions until the Equity approval state is approved and active.

---

## 15. Suggested application data model

The following is an illustrative Flutter domain model. The backend remains the authority for account state, investor type and permissions.

```dart
enum InvestorType {
  regular,
  equity,
  demo,
}

enum InvestorStatus {
  registrationIncomplete,
  kycPending,
  kycUnderReview,
  kycActionRequired,
  kycRejected,
  kycApproved,
  activationPending,
  active,
  suspended,
}

enum EquityStatus {
  notApplicable,
  notRequested,
  pending,
  actionRequired,
  rejected,
  approved,
  active,
}

enum AccountEnvironment {
  production,
  demo,
}

class InvestorAccount {
  final String investorId;
  final InvestorType investorType;
  final InvestorStatus status;
  final EquityStatus equityStatus;
  final AccountEnvironment environment;

  const InvestorAccount({
    required this.investorId,
    required this.investorType,
    required this.status,
    required this.equityStatus,
    required this.environment,
  });

  bool get isActive => status == InvestorStatus.active;

  bool get isDemo =>
      investorType == InvestorType.demo ||
      environment == AccountEnvironment.demo;

  bool get hasEquityAccess =>
      isActive &&
      investorType == InvestorType.equity &&
      equityStatus == EquityStatus.active &&
      !isDemo;
}
```

### Implementation requirements

- Keep investor type, KYC status, account activation and Equity approval as distinct fields.
- Enforce access permissions on the backend, not merely by hiding Flutter UI elements.
- Use separate demo and production financial data boundaries.
- Prevent demo transactions from reaching production payment services or financial ledgers.
- Record administrative approval actions in an auditable history.
- Support registration save-and-resume.
- Store agreement version and acceptance evidence.
- Validate uploaded file types, size and document completeness.
- Apply server-side validation to all financial amounts and investment allocations.
- Use secure authentication and transaction authorization.

---

## 16. Screen inventory summary

| Module | Screens |
|---|---:|
| 1. Splash and Authentication | 6 |
| 2. Individual Registration and KYC | 12 |
| 3. Investor Dashboard | 7 |
| 4. Investment Opportunities and Shipments | 15 |
| 5. My Investments | 8 |
| 6. Wallet and Financial Transactions | 11 |
| 7. Equity Investor | 12 |
| **Total** | **71** |

This is a logical screen inventory. Some screens may be implemented as shared pages, tabs, dialogs or step-based components rather than independent routes.

---

## 17. Recommended implementation sequence

1. **Authentication:** Splash, Welcome, Login and OTP.
2. **Registration:** Individual registration, KYC documents and manual review states.
3. **Investor Dashboard:** Portfolio summary and account navigation.
4. **Investment Opportunities:** Shipment discovery and participation.
5. **My Investments:** Investment details, timeline and settlement.
6. **Wallet:** Deposits, withdrawals, transactions and statements.
7. **Equity Investor:** Equity activation, Treasury and profit distribution.
8. **Demo Environment:** Simulated data, virtual wallet and restricted operations.
9. **Hardening:** Permissions, audit trail, validation, error handling and security testing.

### First UI design deliverable

Start with:
- AUTH-01 – Splash Screen.
- AUTH-02 – Welcome Screen.
- AUTH-03 – Login Screen.
- AUTH-04 – OTP Verification.

Establish the Shehnat visual identity, typography, color tokens, component styles and transition behavior before designing the remaining screens.

---

## 18. Items requiring separate business-rule confirmation

The following details are not fully specified by the current navigation decisions and should be finalized before the corresponding features are implemented:

- Exact KYC document requirements by investor country and nationality.
- Whether KYC approval and account activation are one step or separate steps.
- Whether Demo accounts can be self-created or are issued by Shehnat.
- Demo balance, reset policy and demo data lifecycle.
- Exact Equity contribution, withdrawal and profit allocation formulas.
- Whether Equity Investors require a separate signed agreement or certificate format.
- Applicable investment eligibility, risk disclosures and transaction limits.
- Whether biometric and transaction PIN setup are mandatory or optional.

**Baseline principle:** One Investor App, three investor types, manual KYC approval, administrator-controlled Equity activation, and strict separation between demo and real financial activity.
