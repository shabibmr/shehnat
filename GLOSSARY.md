# Glossary

## Listing

A funded offer to finance one export trade — backed by a Sales Order (from a Buyer) and a Purchase Order (from a vendor) that the Deal Broker already holds — made of one or more Shipments. It has a funding target, a funding completion date, a status and an escrow. It settles once, when every Shipment is sold, using the summed cost of goods and the summed sale price.

## Sales Order

The buyer's order confirming the purchase of the goods in an export trade, already held by the Deal Broker before posting the Listing.

## Purchase Order

The vendor/supplier order for procuring the goods in an export trade, already held by the Deal Broker before posting the Listing.

## Shipment

One container within a Listing, with its own Stage, Step plan, cost of goods and sale price. The Deal Broker declares the number of Shipments when creating the Listing, and it is fixed once the Listing is approved. The Listing's overall Stage is the least advanced Shipment's Stage. Goods are bought only once the Listing is fully funded. Each Shipment has a planned start (days after full funding), so Shipments may run in parallel.

A Shipment that won't be sold to its Buyer (lost, seized, rejected or unpaid) goes through Write-off or Resale, whichever ops proposes and a second staff member approves case by case.

## Write-off

Closing a Shipment that will not be sold, treating it as sold for zero or for any insurance or salvage proceeds recorded, so its loss is shared pro-rata at Settlement. Proposed by ops with a reason and a document, approved by a different staff member.

## Resale

Selling a Shipment's goods to a new Buyer after the original Buyer rejected or failed to pay for them. The Shipment's sale price and sale document come from the Resale. A Resale to a Shareholder needs the owner's approval and a market-price check, and the owner decides at that point whether the Listing becomes a Shareholder Listing.

## Funding target

The total budget of a Listing's trade in US dollars (USD 1,000 – 10,000,000): the sum of every Shipment's expected cost of goods and every planned Step cost, so it always matches the plan the Deal Broker submits together with the Investor share. The Deal Broker also declares an expected sale price per Shipment, which reviewers check against the market; expected profit is derived from these, never entered. The Deal Broker deposit counts toward it, and Investors (and, if needed, the treasury) fund the rest. It is fixed once the Listing is approved.

_Avoid_: shipping budget, total budget (as separate terms; they mean the Funding target).

## Investor share

The % of net profit (profit after the Service fee) that goes to capital, declared by the Deal Broker when creating a Listing, together with the Funding target: a whole number from 40% to 95%. The Deal Broker keeps the rest as the Deal Broker share. For example, at 40% the Deal Broker share is 60%, and the 40% pool is divided pro-rata over every Contribution (Investors, the Deal Broker deposit and any treasury money). Investors see it before they invest, and it is fixed once the Listing is approved.

_Avoid_: profit share, investors' cut.

## Contribution

Any capital put into a Listing, from an Investor, the Deal Broker or the Platform. Profit and loss are shared pro-rata across all Contributions.

_Avoid_: capital provider contribution, company contribution.

## Deal Broker deposit

The Deal Broker's own Contribution, 20% to 90% of the Listing's funding target. It counts toward the target. After the Listing is approved, the Deal Broker pays it from their Wallet, and the Listing goes live in the same step. There is no bank transfer, finance confirmation or "deposit sent" flag. It can be waived when the Buyer is a Shareholder (see Deposit waiver).

## Deposit waiver

A staff decision that the Deal Broker pays no Deal Broker deposit, allowed only when the Buyer is a Shareholder. Owner or finance set it during the Listing review, and it is locked once the Listing is approved. In place of the deposit, the treasury puts in a stand-in Contribution (20% of the funding target by default, a setting of its own) when the Listing goes live. Investors fund the rest, and any balance still unfunded once the Listing is Overdue is filled from the treasury in the usual way. All or nothing: the Deal Broker pays the full deposit or none. The Deal Broker still receives the Deal Broker share, but earns nothing on capital.

_Avoid_: manager capital waiver, zero-deposit listing.

_Avoid_: company capital, manager capital.

## Deal Broker share

The Deal Broker's performance cut of net profit (100 minus the Investor share %), paid only when net profit is above zero. Separate from the profit the Deal Broker earns on their Deal Broker deposit as a Contribution.

## Service fee

The Platform's charge of 1% of the sale price, taken only on a profitable Listing and never more than the gross profit.

_Avoid_: service charge, platform revenue (that is the account the fee lands in).

## Reserve fund

A Platform money pot kept apart from the treasury. It receives whatever is left of the treasury's profit on a Shareholder Listing after the Shareholder share is paid (25% by default). It can never go negative, and only the owner moves money out of it, at their discretion.

_Avoid_: reserve, reserves (as a loose name for the treasury).

## Wallet

A user's balance on Shehnat in US dollars. It is funded through the payment gateway, and only an approved Investor or Deal Broker can top it up. Investors invest from it, Deal Brokers pay their Deal Broker deposit from it, and withdrawals leave from it.

## Blocked country

A country on the configurable blocked list. People and businesses living or registered there cannot take part, and Listings and bank payouts cannot involve it. A user's country is checked when they submit, when they are approved, and again on every top-up, investment, deposit and withdrawal. Nationality is not checked. A Contribution already in a Live Listing when its owner is suspended or blocked stays in and shares the result, but the payout is held in their Wallet until compliance clears it.

## Cycle

The planned length of a Listing from full funding to the last Shipment's Goods sold: the latest Shipment's planned start plus its planned Step durations. It is derived from the Step plan, never entered. A Listing past its Cycle is Late.

## Late

A Listing past its Cycle, or a Step past its planned duration. It is flagged to staff, and Investors see the revised expected date. Nothing happens automatically and nobody is penalised.

## Overdue

A Listing that is live at Stage 0 and has passed its funding completion date (specified on the Listing post) without being fully funded. Staff may fill the remainder from the treasury (subject to the usual maker-checker approval) or leave it open. Nothing is cancelled or filled automatically.

_Note (not built yet):_ the current code and migrations still check a fixed global setting (`funding.overdue_days`, default 5 days after `live_at`) instead of a per-Listing funding completion date. Whether `funding.overdue_days` is fully replaced or kept as a default/fallback is still to be confirmed before implementation.

## Top-up

Money added to a Wallet through a payment gateway payment that the user starts for a stated USD amount. The gateway's signed confirmation credits exactly that amount, once per payment. The user always receives the full amount, and the gateway's fee is the Platform's cost.

Until a gateway is chosen (ADR 0025), a Top-up is a bank transfer to the company account that one staff member records and a different one approves; the amount that arrives is credited. A wrong entry is reversed the same way, never edited.

## Withdrawal

A request to move money out of a Wallet. The amount is held at once. Finance, or the owner for USD 10,000 and above, approves it, and only then is it paid out through the payment gateway. If the payout fails, the held money returns to the Wallet automatically and the user is told, and they can request again.

Until a gateway is chosen (ADR 0025), finance claims an approved Withdrawal, sends the bank transfer and records it, and a different staff member confirms it as paid or failed.

## Settlement

The final step of a Listing: the sale is recorded and every Contribution is paid out its capital plus or minus its share of the result, in one transaction. Ops can propose it only once every Shipment has reached Goods sold (or been written off) with its Sale proceeds received in escrow and a sale document (invoice or proof of payment). Each Shipment's sale price is the Sale proceeds actually received, and the Listing's sale price is their sum. A different staff member (finance or owner) approves it before any money moves, or sends it back to ops with a reason.

## Cancelled

A Listing ended before any Shipment's goods are purchased, by ops or the owner with a reason. Every Contribution is refunded in full. Once the first Shipment is bought a Listing cannot be cancelled, only settled, even at a loss.

## Rejected

A Listing, or an Investor or Deal Broker registration, that a reviewer has turned down for good, with a reason. It is final and cannot be resubmitted: the Deal Broker lists again from scratch, and a rejected registration can only be reopened by the owner, with a reason. To ask for changes instead, the reviewer Returns it.

_Avoid_: declined.

## Returned

A Listing, or an Investor or Deal Broker registration, that a reviewer has sent back with a reason so it can be fixed. The Deal Broker or applicant edits and resubmits it, as many times as needed, which puts it back in review and clears the reason and assignment. Earlier returns and their reasons stay in its history. Unlike Rejected, it is not a refusal.

_Avoid_: sent back, rejected (when the item can still be resubmitted).

## Draft

A Listing the Deal Broker is still preparing: private to them, freely editable or deletable, and unseen by staff until submitted for Listing review.

## Listing review

A reviewer's check of a submitted Listing, ending in approval, Revised terms, Returned or Rejected.

## Revised terms

Changes a reviewer makes to a Listing under review (any term, including amounts, the Investor share and the Step plan), sent to the Deal Broker to accept before the Listing can be approved. If the Deal Broker declines, the Listing is Returned to them to edit and resubmit.

_Avoid_: counter-offer, amendment.

## Withdrawn

A Listing ended before it went Live, with no money moved: by the Deal Broker at any point before Live, or automatically when the Deal Broker leaves Revised terms unanswered or an approved Listing's Deal Broker deposit unpaid for 14 days (a setting). It is final; the Deal Broker lists again from scratch.

_Avoid_: expired, abandoned.

## Shariah compliance

A product requirement: Shehnat must be structured so a Shariah board can certify it. The existing vocabulary (Investor, Deal Broker, Deal Broker share, Service fee) is kept as it is. Until a Shariah board certifies it, Shehnat does not call itself halal or Shariah-compliant anywhere in the product; the "Halal Investments" tagline appears only inside the logo artwork.

_Open question_: the Service fee is charged on sale price, which a Shariah board may challenge.

## Prohibited goods

Goods that may not be listed because they are excluded on Shariah grounds. The list is configurable and shown to Deal Brokers when they create a Listing. A reviewer rejects a Listing for such goods, with a reason. The final list comes from the Shariah board.

## Deal Broker negligence

Misconduct or failure of duty by a Deal Broker (for example breach of the agreed terms or mishandling the goods) that makes the Deal Broker personally liable for the resulting loss.

_Open question_: how a finding is made and how the loss is recovered (deferred).

## Deal Broker

A person or business, anywhere, who lists a trade on Shehnat and puts in their own capital. A Deal Broker is either a **Business** or an **Individual trader**. If a Deal Broker is suspended or their country becomes a Blocked country while a Listing is Live, ops takes over their Steps, the Listing runs on (or is Cancelled, if no goods are bought yet), and their payout is held in their Wallet until compliance clears it.

_Avoid_: Manager, Company (both are legacy names still used in the code, API and database for the same concept, not separate roles).

## Exposure limit

The most a single Deal Broker may have at stake on Shehnat at once: the sum of the Funding targets of their Listings in review, approved or Live. A platform-wide default applies (a setting), and the owner can set a different limit for an individual Deal Broker. It is checked when a Listing is submitted and again when it is approved.

## Shareholder

A part-owner of Shehnat (the plan is about 10, each holding 1%), mostly importers. The stake is bought and documented outside the platform. On Shehnat, a Shareholder is an existing approved Investor or Deal Broker account that the owner has marked as a Shareholder. Shehnat does not sell shares or pay dividends. A Shareholder acting as a Deal Broker has the usual Deal Broker benefits and obligations, including paying their own Deal Broker deposit.

_Avoid_: equity investor (clashes with Investor).

## Buyer

The party who buys a Listing's goods, recorded by country. If the Buyer is a Shareholder, staff record which Shareholder during the Listing review. The Deal Broker does not choose this, and the Shareholder does not confirm it.

## Treasury

The Platform's own capital. It can put money into a Listing as the stand-in under a Deposit waiver, to fill the balance of an Overdue Listing, or as an Overrun fill. Each of these is a Contribution that shares profit and loss pro-rata like any other.

## Shareholder Listing

A Listing whose Buyer, or whose Deal Broker, is a Shareholder. The profit on every treasury Contribution on it is split at Settlement: the Shareholder share (75% by default, a setting fixed for the Listing when it is approved) is paid to the Shareholder's Wallet, and the rest goes to the Reserve fund. If the Deal Broker and the Buyer are two different Shareholders, they split the Shareholder share equally. If one Shareholder is both, they receive all of it. A loss on treasury Contributions is borne by the treasury alone: the Shareholder takes none of it, and the Reserve fund is not drawn on automatically. Investors are told that a Listing is a Shareholder Listing (and whether the deposit was waived), but not which Shareholder.

_Avoid_: equity investor listing, related listing.

_Open question_: related-party pricing. A Shareholder-Buyer who pays a low sale price lowers the Investors' profit. The reviewer checks the expected sale price against the market before approval, and the Settlement approver checks the sale document against it, but there is no fixed tolerance yet.

_Open question_: a Shariah board may treat the Shareholder share as a hidden discount to the Buyer on the sale price.

## Step plan

The ordered list of Steps a Shipment goes through (for example Ordering, Advances, Purchase, Payments, Transportation, Clearance, Receipts, Invoicing). It starts from a standard template, the Deal Broker adjusts it when submitting the Listing, and the reviewer approves or edits it as part of the Listing review. Every Shipment in a Listing gets its own copy of the approved plan. It is locked once the Listing is live; later changes are proposed by the Deal Broker or ops, approved by a reviewer (and by finance for any cost change), and recorded in the timeline. A Stage already reached never goes backwards. Each Stage from Goods purchased to Goods sold must have at least one Step tagged with it.

## Step

One unit of work in a Step plan, with an owner, a planned duration, expected costs, an optional Stage tag and required documents. The reviewer decides which documents each Step requires.

## Step owner

The Shehnat user responsible for a Step: the Deal Broker or a named staff member. Outside parties are not owners.

## Counterparty

The outside party involved in a Step (freight forwarder, customs broker, supplier), recorded as plain text. A Counterparty has no login and does not change a Step's status.

## Step cost

A cost attached to a Step, first as an expected amount set in the Step plan, then as an actual amount. Unplanned Step costs can be added during the shipment and need finance approval. Every Step cost is paid by platform ops from the Listing's escrow, with proof attached, and the total paid may not exceed the capital raised. Paid Step costs are deducted from the sale price, together with the cost of goods, to give net profit. Investors see every Step cost, expected and actual.

_Avoid_: expense (implies the Deal Broker pays and is reimbursed).

## Sale proceeds

The money a Buyer pays for a Shipment, paid to Shehnat and credited to the Listing's escrow. A shortfall against the invoice is recorded with a reason. Sale proceeds stay in escrow until Settlement, except that finance may approve using them to pay a later Shipment's costs instead of an Overrun fill.

_Avoid_: revenue, sale price (that is the figure Settlement uses, equal to the proceeds received).

## Overrun fill

A treasury Contribution that covers actual costs (cost of goods plus Step costs) beyond the capital raised and any Sale proceeds finance allows to be used, requested by ops with proof and approved by finance or the owner, with no cap. Like any Contribution it shares profit and loss pro-rata, so it dilutes the other Contributions' slices.

_Avoid_: top-up (that is a Wallet payment), extra funding.

## Step state

Where a Step is in its life: planned, in progress, done, verified, plus blocked and skipped (skipping needs a reason and a reviewer's approval; a skipped Step counts as done for its Stage tag, and its planned cost is not paid). A Step cannot be done until its required documents are uploaded, and Steps that need verification (payment, customs, sale) must be verified by ops (the same ops user who marked it done may verify it). A Step past its planned duration is Late.

## Stage

The fixed milestone sequence (Funding open to Profit paid out) that investors see. A Shipment's Stage is driven by its Steps: a Step may carry a Stage tag, and the Shipment reaches a Stage when every Step tagged with that Stage or an earlier one is done (and verified, where required). Nobody advances a Stage by hand.

## Timeline

The time-ordered record of a Listing's Step state changes, each with who, when and a note. Everyone with access to the Listing sees the same timeline, including Investors: steps, owners, durations, states, dates, Step costs and sale prices, expected and actual. Investors also see the Listing's figures (expected profit, Deal Broker deposit, Deal Broker share, and the Settlement breakdown with other Investors anonymised). Only uploaded documents are hidden from them. Registration (Investor or Deal Broker) keeps its own separate history of states and attempts, shown as a timeline too.
