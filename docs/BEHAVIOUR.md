# HisaabTrackerr — Behaviour Checklist (Regression Gate)

> **Instructions for owner:** Before Phase 1 changes anything, test each item on your real Android device(s) and replace `[ ]` with `[x]` under the right column (**works / broken / never worked**). Every later phase must keep every **works** item working.

---

## A. Hisaab (Personal Ledger — Local SQLite)

| # | Flow | Steps to check | works | broken | never worked | Notes |
|---|---|---|---|---|---|---|
| 1 | SMS → popup → Save | Receive a real bank debit/credit SMS → overlay popup opens → pick category → Save → appears in MyMoney | [ ] | [ ] | [ ] | |
| 2 | SMS → popup → Dismiss | Receive a promo/loan SMS or dismiss a popup → does not save, trains learner | [ ] | [ ] | [ ] | |
| 3 | Manual SMS spoof block | Receive a personal SMS containing `"100000 credit"` → popup does NOT open | [ ] | [ ] | [ ] | |
| 4 | Duplicate SMS dedup | Receive the same transaction SMS twice within 30s → only one popup & record | [ ] | [ ] | [ ] | |
| 5 | Home-screen widgets | Add Hisaab widgets to home screen → totals update after adding a transaction | [ ] | [ ] | [ ] | |
| 6 | Bank statement import (PDF) | Open Import Statement → pick a bank PDF (including password-protected) → parse → import without duplicates | [ ] | [ ] | [ ] | |
| 7 | PDF statement export & share | Export a monthly PDF statement → opens/shares cleanly | [ ] | [ ] | [ ] | |
| 8 | CSV export | Export CSV → saves file cleanly and opens in Excel/Sheets | [ ] | [ ] | [ ] | |
| 9 | Backup database | Profile / Hisaab settings → Backup DB → saves backup file | [ ] | [ ] | [ ] | |
| 10 | Restore database | Restore DB from backup → recent transactions appear correctly | [ ] | [ ] | [ ] | |
| 11 | Daily WhatsApp statement | Scheduled daily alarm fires → generates PDF → triggers WhatsApp auto-send (if enabled) | [ ] | [ ] | [ ] | |
| 12 | Accounts, Budgets, Categories | Add/edit/delete account (bank/card), budget, and category (icon/order/hide) | [ ] | [ ] | [ ] | |

---

## B. Auth, Profile & App Lifecycle

| # | Flow | Steps to check | works | broken | never worked | Notes |
|---|---|---|---|---|---|---|
| 13 | Signup (new email) | Create a new account with email + password + display name | [ ] | [ ] | [ ] | |
| 14 | Email login | Sign out → sign back in with email + password | [ ] | [ ] | [ ] | |
| 15 | Username login | Sign out → sign back in using username (before session exists) | [ ] | [ ] | [ ] | |
| 16 | Forgot password (app account) | Request account password reset email → complete reset | [ ] | [ ] | [ ] | |
| 17 | Secure Account screen | Party user with `must_change_credentials` sees Secure Account gate | [ ] | [ ] | [ ] | |
| 18 | Minimize & reopen | Minimize app on any tab → reopen from launcher → stays on same screen without reloading or blank flash | [ ] | [ ] | [ ] | |
| 19 | Permission gate on open | Disable notifications in Android Settings → reopen app → permission dialog pops up and opens Notification Settings on Grant | [ ] | [ ] | [ ] | |
| 20 | Unified Profile & logs | Open Profile → view local audit logs (`hisaab_activity.log`) and Split quick actions | [ ] | [ ] | [ ] | |

---

## C. Split (Shared Expenses — Supabase)

| # | Flow | Steps to check | works | broken | never worked | Notes |
|---|---|---|---|---|---|---|
| 21 | Friend request in-app | Add friend by email/username → appears as Sent for sender and Incoming for receiver → Accept/Decline updates both | [ ] | [ ] | [ ] | |
| 22 | Cancel & re-send friend request | Cancel a sent request → send again → receiver gets Accept/Decline again | [ ] | [ ] | [ ] | |
| 23 | Friend request by email | Click Accept/Decline in email → updates `split_friends` in app | [ ] | [ ] | [ ] | |
| 24 | Remove friend | Remove an accepted friend → disappears for both | [ ] | [ ] | [ ] | |
| 25 | Group create | Create a new Split group → appears in Groups list | [ ] | [ ] | [ ] | |
| 26 | Group invite by email (app installed) | Invite existing user by email → tap link → opens app (or FCM notification arrives) → joins & becomes friends with all members | [ ] | [ ] | [ ] | |
| 27 | Group invite by email (app NOT installed) | Invite unregistered email → tap link on Android → redirects to `HisaabTrackerr.apk` download | [ ] | [ ] | [ ] | |
| 28 | Join group by code | Enter invite code in Join Group → joins and shows up in group & Friends list | [ ] | [ ] | [ ] | |
| 29 | Group members in Friends list | Email-invited & link-joined members appear in main Split → Friends list | [ ] | [ ] | [ ] | |
| 30 | Creator removes group member | Group creator removes another member (with confirm dialog) → removed for all | [ ] | [ ] | [ ] | |
| 31 | Delete / leave group | Creator deletes group or member leaves group | [ ] | [ ] | [ ] | |
| 32 | Add expense (equal / exact / %) | Record expense in group → Who Owes Whom & Balances update in real time | [ ] | [ ] | [ ] | |
| 33 | Delete expense | Delete an expense → balances recalculate | [ ] | [ ] | [ ] | |
| 34 | Settle up | Record settlement payment → balances decrease | [ ] | [ ] | [ ] | |
| 35 | Group chat & `@mentions` | Send chat message with `@name` → autocomplete opens → message syncs in real time → `@mention` highlights | [ ] | [ ] | [ ] | |
| 36 | Activity feed | Real actor names, group names, and INR amounts show; chat messages do NOT appear in Activity | [ ] | [ ] | [ ] | |
| 37 | Push notification (app closed/killed) | Send chat message from Account A while Account B is swiped away → Account B receives WhatsApp-style push notification in system tray | [ ] | [ ] | [ ] | |
| 38 | Push notification (app open) | Send chat message from Account A while Account B is open → Account B sees notification without duplicate spam | [ ] | [ ] | [ ] | |

---

## D. Party Tracker (Friends Agreement — Supabase)

| # | Flow | Steps to check | works | broken | never worked | Notes |
|---|---|---|---|---|---|---|
| 39 | First-time Party password setup | Open Party → create & confirm password → acknowledge data-loss warning → asked to enable biometrics | [ ] | [ ] | [ ] | |
| 40 | Party biometric unlock | Re-open Party tab → fingerprint/biometric prompt launches automatically (never on Hisaab/Split/Profile!) | [ ] | [ ] | [ ] | |
| 41 | Party manual password fallback | Tap `Enter password manually` → unlock with password | [ ] | [ ] | [ ] | |
| 42 | Party re-lock on tab switch / pause | Switch from Party to Split (or minimize app) → return to Party → locked again | [ ] | [ ] | [ ] | |
| 43 | Party Security (Rules tab) | Toggle Biometric Unlock, run Reset Password, run Forgot Password (emails current password) | [ ] | [ ] | [ ] | |
| 44 | Party Dashboard | Shows live member obligations, Who Owes Whom, You Owe / Owed to You in ₹ | [ ] | [ ] | [ ] | |
| 45 | Party Birthdays | View birthdays, add birthday, vote | [ ] | [ ] | [ ] | |
| 46 | Party IPOs | View IPO list, record allotment/application | [ ] | [ ] | [ ] | |
| 47 | Party History | View settled/historical events without overflow | [ ] | [ ] | [ ] | |
| 48 | Party Rules | View agreement rules with live dynamic rupee limits | [ ] | [ ] | [ ] | |
| 49 | Party Claims & Approvals | Claim an obligation → another member sees Approve button → status updates | [ ] | [ ] | [ ] | |
| 50 | Party Admin screen | Reachable and updates rule limits | [ ] | [ ] | [ ] | |
| 51 | Declare special party | Open Party → declare a special party for the current year → creates pending obligation(s) with exact ₹ amount matching `rules_config.special_party_amount` | [ ] | [ ] | [ ] | |
