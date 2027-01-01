# Privacy Policy — Smart Money

**Last updated:** 2027-01-01

Smart Money ("the App") is a local-first personal and household wealth management application. Your financial privacy is fundamental.

## 1. Information Storage
All financial records you enter — including people, households, accounts, transactions, purchases, shared expenses, settlements, investments, loans, and audit runs — are stored locally on your device. Smart Money does **not** operate a cloud account server and does **not** transmit, sell, or share your financial records with any third party.

## 2. Network Usage
The App makes optional HTTPS requests solely to public currency exchange-rate services (`open.er-api.com` and `api.frankfurter.dev`) to retrieve current exchange rates. Only the selected 3-letter ISO currency code (e.g., `INR`, `USD`, `EUR`) is sent in the request. No personal or financial amounts, names, or account details are transmitted.

## 3. Security
- Device app lock (biometric/PIN) stores verification material in platform secure storage (Android Keystore).
- Exported backups are encrypted with AES-256-GCM using a passphrase chosen by you.
- Android automatic cloud backup (`allowBackup`) is disabled to prevent unencrypted copies of financial data.
- Diagnostic logs redact sensitive fields and never include passwords, PINs, or encryption keys.

## 4. Data Control & Deletion
You retain full ownership and control of your data. You can edit, archive, export, restore, or permanently erase your local data at any time in **Settings → Data Management**, or by uninstalling the App.

## 5. Contact
For privacy questions or support, open an issue at: https://github.com/tijothomas131989/Smart-Money/issues
