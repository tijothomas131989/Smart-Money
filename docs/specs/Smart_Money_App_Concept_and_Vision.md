# Smart Money
## App Concept, Vision, Mission, Objectives and Complete User Experience

**Product identity:** Smart Money | Premium Personal Wealth Management  
**Slogan:** Take control of your money, secure your future.  
**Product approach:** A practical, trustworthy money-management companion for ordinary people, families, flatmates, small households and people managing personal and professional finances.  
**Technology direction:** Flutter and Dart, built with Clean Architecture for cross-platform use.

---

# 1. What Smart Money Is

Smart Money is one place where a person can understand and manage their money without needing accounting knowledge.

It helps people answer everyday questions:

- How much money do I have?
- Where is my money kept?
- How much did I earn and spend?
- What do I owe, and what do other people owe me?
- How are my loans progressing?
- What do my investments and other assets look like?
- How much did our household or group spend?
- How should a shared purchase be divided?
- Where is my money going over time?
- What is my overall financial position?

The app must use familiar words, simple explanations and sensible defaults. Users should not need to understand databases, ledgers, financial-engine terminology or software concepts to use it.

Smart Money is not only an expense tracker. It brings together everyday transactions, accounts, loans, investments, personal and professional finances, shared purchases, settlements, reports and financial analysis.

# 2. Vision

To make reliable personal and household money management understandable and accessible to ordinary people, helping them make informed decisions through a clear view of their complete financial picture.

# 3. Mission

- Make recording income, expenses and purchases quick and understandable.
- Show a truthful picture of money across cash, banks, wallets and other accounts.
- Help people manage personal, household and professional finances without mixing their ownership.
- Make shared spending among flatmates, friends and families easy to record and settle.
- Make loans, repayments, investments and liabilities understandable.
- Explain financial patterns using clear figures and useful analysis.
- Protect personal financial information and preserve trustworthy records.
- Work consistently across supported devices and platforms.

# 4. Product Principles

## 4.1 Designed for common people

The app must be understandable to someone who has never used financial software.

- Use everyday language such as “Money received”, “Money spent”, “Account balance”, “You owe” and “They owe you”.
- Explain unfamiliar financial terms at the point where they appear.
- Avoid technical labels in the user interface.
- Use familiar examples and guided forms.
- Ask only for information needed for the task.
- Offer sensible defaults without hiding important financial choices.
- Keep advanced details available when the user needs them.
- Never make users understand accounting rules to record a normal purchase.

## 4.2 Trust before decoration

Every number must come from a real saved record or a clearly identified data source. Never display invented balances, fake charts, fake exchange rates, placeholder activity or pretend audit results.

## 4.3 Compact and calm

The interface must be compact, readable and practical. It should not feel crowded, but it must not waste space with oversized cards, huge headings, decorative blocks or excessive blank areas. Put important figures first and details one level deeper.

## 4.4 One complete product

A visible control must lead to a real working feature. Every form must save to the correct data source. Every list must load real records. Every chart must use actual calculations. Every route must lead to a completed page or a clearly handled access condition. Do not ship dummy sections, decorative buttons, fake loading states or disconnected UI.

## 4.5 Respect ownership

Personal ownership, professional ownership, account ownership and household membership are separate facts. A person being part of a household or sharing a purchase does not automatically make them an owner of another person's account, asset or loan.

# 5. Who Smart Money Is For

- Individuals managing everyday income and spending.
- Couples and families tracking shared household finances.
- Flatmates and bachelors sharing groceries, bills and household purchases.
- People with more than one bank account, cash wallet or payment app.
- Employees receiving salary and people earning from business or other sources.
- People managing personal and professional accounts separately.
- People with loans, repayments, investments and other assets.
- People who want clear reports without learning accounting software.

# 6. Main App Navigation

The mobile app has a fixed app bar and fixed bottom navigation.

**Bottom navigation order:**

1. Home
2. Transactions
3. Accounts
4. Central FAB
5. Wealth
6. Analysis
7. Settings

The central FAB is the main Add button, not a separate page. It gives quick access to common tasks such as adding income, an expense, a transfer, a purchase, a shared purchase, an investment, a loan or a loan repayment.

Secondary pages such as People, Households, Categories, Reports, Audit and Notifications are reached from relevant pages or Settings/More entry points. They must still be complete, real features with proper navigation.

The app bar remains fixed while the page content scrolls. The bottom navigation remains fixed on primary app pages. The layout adapts to supported screen sizes while retaining the same understandable navigation structure.

# 7. Home: Understand Your Money Quickly

Home gives a short, truthful overview of the selected person or household.

It includes:
- A clear person/household scope selector.
- The selected reporting currency.
- Net worth: assets, liabilities and the resulting net position.
- Income, expenses and net cash flow for a selected period.
- A compact view of account balances.
- A compact view of investments.
- A compact view of loans and liabilities.
- Recent transactions.
- Useful observations based on real records.
- A current-value currency converter.

## Currency converter on Home

Users can select a source currency, target currency and amount. Smart Money displays the converted value, rate, rate time and source. It clearly identifies whether the rate is live, cached or unavailable. A cached rate is never presented as live.

The converter is for information. It does not silently change saved account balances or historical transactions. Any conversion used in a report must have a traceable rate, time, source and reporting currency.

# 8. Transactions: Record and Find Money Movement

Transactions show money entering, leaving or moving between accounts.

Types:
- Income
- Expense
- Transfer between the user's own accounts

Users can add, view, search, filter, sort and correct transactions with a clear history.

Each transaction identifies its date, amount, currency, category, account, person/household scope and description. A transfer between the user's own accounts is not income or spending.

Purchases can include item details. The app must prevent the same purchase from being counted once as a transaction and again as separate product expenses.

# 9. Accounts: See Where Money and Financial Commitments Are

Accounts is the central place to view the user's financial accounts. It is not limited to bank accounts.

It can include:
- Cash and physical wallets.
- Bank and savings accounts.
- Digital wallets and payment services.
- Credit cards and other credit accounts.
- Personal accounts.
- Professional or business accounts.
- Investment-platform accounts.
- Loan accounts and other liability accounts.
- Other supported financial accounts.

Each account has an appropriate type, owner, currency, balance or outstanding amount, status and related activity. The app must not force every account type into the same balance calculation.

## Shared Expenses & Settlements inside Accounts

Shared Expenses & Settlements is a section within Accounts. It is not a replacement for the Accounts page.

This feature is useful for flatmates, bachelors, families and groups who buy shared items over time.

Example:
- One person buys milk, bread and cleaning supplies.
- They add each item through the FAB.
- They choose which saved people share each item.
- Milk may be shared by three people, while cleaning supplies may be shared by five.
- Smart Money calculates each person's share.
- More purchases can be added during the week or month.
- The purchases appear together in a selected sharing period.
- The group can review who paid, each person's share, repayments and remaining amounts.

Users can choose an equal split, a custom amount or a suitable quantity-based split. They can record repayments and see whether each person's amount is unpaid, partly paid or settled.

The original purchase is recorded once. Other people's shares are tracked as amounts to receive, not duplicated expenses. Repayments settle those amounts and are not counted as new income.

# 10. Wealth: Investments, Assets and Loans

Wealth gives users a clear view of longer-term financial holdings and commitments.

## Investments

Users can record investments and their contributions, current valuations and performance. Supported groupings include profitable ventures, share market, cryptocurrency/Bitcoin, other/non-profitable holdings and charity/donation records.

The app distinguishes money invested from current estimated value. It shows the valuation date and whether the value is manually entered, imported or supplied by a verified source.

## Loans and liabilities

Users can record personal, business, car, house and gold loans, with room for additional loan types.

The app explains:
- Original loan amount.
- Amount of principal repaid.
- Remaining principal.
- Interest, fees and penalties where applicable.
- Total outstanding amount.
- Payment history.
- Next payment date.
- Progress and estimated closing date when calculable.

Loan repayments must be divided correctly between principal, interest, fees and penalties. The app must not assume the entire payment reduces the principal.

# 11. Analysis: Understand Patterns and Changes

Analysis is a primary bottom-navigation destination. It helps users understand what their records mean.

It includes compact, filterable views of:
- Income and spending over time.
- Cash flow and net worth.
- Spending by category.
- Account balance movement.
- Product purchase patterns.
- Shared purchases and settlement balances.
- Investment allocation and performance.
- Loan balances and repayment progress.
- Individual and household comparisons.
- Currency exposure and conversions where reliable data exists.

Every chart or comparison must show its period, scope and currency. Exact figures must be available. Different currencies must not be combined without a clear conversion basis. Estimates must be labelled as estimates.

# 12. People and Households

People are saved once and can be selected again in shared purchases, household views and other supported records.

A person may have their own accounts, income, expenses, investments and loans. A household or shared-living group can contain multiple people and shared spending records.

The app keeps ownership separate from membership. Removing someone from a current group must not erase old shared purchases or settlement history.

# 13. Reports

Users can create understandable reports for:
- Transactions.
- Income and expenses by category.
- Product purchases.
- Shared purchases and settlements.
- Investments.
- Loans.
- Complete financial statements.
- Individual finances.
- Household finances.
- Financial audit results.
- Custom selected periods and scopes.

Reports must show their period, currency, filters, generated time and any data limitations. Exports must contain real records and calculations.

# 14. Security and Privacy

Financial records are private. Smart Money must protect stored information, restrict access appropriately, secure backups and avoid exposing personal details in logs or exports.

A household relationship does not grant access to all of another person's private finances. Sharing a report or exporting sensitive information requires a deliberate user action.

# 15. What Success Looks Like

Smart Money succeeds when a non-technical user can:

1. Set up their people, households and accounts without developer assistance.
2. Record income or an expense quickly.
3. Understand where their money is held.
4. See a reliable balance and financial overview.
5. Record a shared purchase item by item and know what each person owes.
6. Track repayments without double-counting expenses or income.
7. Understand loan balances and repayments.
8. See investment and asset information with clear valuation dates.
9. Understand spending and cash-flow patterns.
10. Create a useful report.
11. Trust that their information is private and their numbers are traceable.

# 16. Permanent Product Boundary

Smart Money must never become a collection of attractive but disconnected screens. Every feature must have a real user purpose, a defined data model, correct business rules, working save/read/update flows, clear navigation and tests.

If a feature is not implemented end to end, it must not be presented as available. Do not fill unfinished areas with dummy cards, sample transactions, fake charts, placeholder buttons, hardcoded success messages or pretend data.

**The guiding promise:** Smart Money should make money management easier for ordinary people while keeping every number honest.
