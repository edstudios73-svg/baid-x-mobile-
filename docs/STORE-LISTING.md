# BAID X: Google Play and App Store pack

Everything the two stores ask for, ready to paste. App ID on both stores: `com.baidx.app`.
Developer: Baiden Creatives, East Legon, Accra. Support: info@baidencreatives.org, +233 20 607 1106.

## 1. What the app already does for the stores

| Store rule | Where it is handled |
| --- | --- |
| Delete account inside the app | Profile → Delete account (`delete_my_account()`), web page `https://www.baid-x.com/privacy.html#delete` |
| Report and block for user content (chats, profiles) | Report and Block on every member card and in chat (⋮), Profile → Blocked people, reports reach staff in Mission Control within 24 hours |
| Digital goods must use store billing | Store builds do not sell plans, boosts or verification (`sellsDigitalInApp` in `billing_screen.dart`); they are sold on the website only. Wallet top-ups and escrow pay for real-world work, which both stores allow outside their billing |
| Privacy policy | `https://www.baid-x.com/privacy.html` |
| Terms | `https://www.baid-x.com/terms.html` |
| iOS privacy manifest | `ios/Runner/PrivacyInfo.xcprivacy` |
| iOS permission texts | Photos, camera and files in `ios/Runner/Info.plist` |
| Icons | Android adaptive icon, iOS 1024 icon without transparency, Play 512 icon (store pack) |
| Signed Android build | Upload key `baidx-upload.jks` (kept by the owner, never in Git), `android/key.properties` |

## 2. Listing text

**App name:** BAID X

**Short description (Play, 80 max):**
Find verified tradespeople in Ghana, hire safely and pay through escrow.

**Subtitle (App Store, 30 max):**
Verified trades, safe payments

**Full description:**

BAID X helps you find skilled people you can trust and pay them safely.

Find verified professionals
Search masons, electricians, carpenters, plumbers, drivers, designers and more across Ghana. A BAID X badge is earned, not bought: our team checks the profile, the Ghana Card, the trade and past work by hand.

Check before you pay
Someone says they are on BAID X? Type their name and see their badge in seconds.

Pay through escrow
Your money waits safely until you approve the work. No cash up front to someone you have not checked.

Run your work in one place
Post jobs, get applications, chat with end-to-end encryption, manage projects, teams and project managers, and keep a record of every job and payment.

For every kind of work
Workers, clients, project managers, suppliers of materials and equipment, and companies each get the tools they need.

Know what work costs
See typical day rates set by professionals in your area before you agree a price.

BAID X is run by Baiden Creatives, East Legon, Accra.

**Keywords (App Store, 100 max):**
artisan,trades,hire,Ghana,escrow,electrician,mason,plumber,carpenter,jobs,verified,workers,Accra

**Category:** Business (both stores). Secondary on App Store: Productivity.

## 3. Graphics (in the pack sent with this file)

- `play-icon-512.png`: Play app icon.
- `play-feature-graphic-1024x500.png`: Play feature graphic.
- `play-*.png` (1080x1920): Play phone screenshots.
- `appstore-*.png` (1290x2796): App Store 6.9-inch iPhone screenshots.

Signed-in screenshots (dashboard, chats, wallet) sell the app better. After launch, sign in on a phone and replace these.

## 4. Google Play: Data safety form

Data collected: yes. Data shared with third parties: no (Supabase and Paystack process data for us, which Play does not count as sharing). Encrypted in transit: yes. Users can ask for deletion: yes (in the app and at the deletion URL).

| Data type | Collected | Purpose | Optional |
| --- | --- | --- | --- |
| Name | Yes | App functionality, account management | No |
| Email address | Yes | Account management, communications | Phone or email |
| Phone number | Yes | Account management, communications | Phone or email |
| User IDs | Yes | Account management | No |
| Photos | Yes | App functionality (profile photo, portfolio, ID for verification) | Yes |
| Files and docs | Yes | App functionality (chat attachments, certificates) | Yes |
| Messages (in-app) | Yes | App functionality (end-to-end encrypted chats) | Yes |
| Other user-generated content | Yes | App functionality (jobs, reviews, projects) | Yes |
| Purchase history | Yes | App functionality (wallet, escrow, receipts) | Yes |
| Approximate location | No (members type their town; the app never reads GPS) | | |
| Crash logs, analytics, ads ID | No | | |

Account deletion URL: `https://www.baid-x.com/privacy.html#delete`

## 5. App Store: App Privacy answers

Tracking: No. Data linked to the user, used for App Functionality only: Name, Email Address, Phone Number, User ID, Photos or Videos, Other User Content, Emails or Text Messages (in-app chats), Purchase History, Other Financial Info (wallet and payout details). Nothing used for tracking or advertising. These match `PrivacyInfo.xcprivacy`.

## 6. Content rating

Play (IARC) and App Store age rating questionnaire:
- Violence, sexual content, profanity, drugs, gambling: none.
- Users can talk to each other: yes (chat), with report and block.
- Users can share their location: no (only a typed town).
- Digital purchases: none in the store apps.
- Expected result: Everyone / 4+ with "Users interact". On the App Store choose 17+ only if asked about unrestricted web access (the app opens only baid-x.com pages, so answer No).

Target audience (Play): 18 and over.

## 7. App review

**Demo account (both stores ask for one):** create a real member before you submit, for example a worker with email `review@baidencreatives.org` and a strong password, complete the profile, then put the email and password in:
- Play Console → App content → App access → "All or some functionality is restricted".
- App Store Connect → App Review Information → Sign-in required.

Never use a staff (Mission Control) login for this.

**Notes for the reviewer (paste):**
BAID X connects people who need work done in Ghana with verified tradespeople. Sign in with the demo account above. Plans, boosts and verification are sold only on our website and cannot be bought in this app. The wallet tops up with real money through Paystack and pays for real-world work (construction and trade jobs) through escrow, which is a physical service. Users can report or block anyone from a profile or a chat, and delete their account at Profile → Delete account.

## 8. Encryption (App Store export compliance)

Chats use end-to-end encryption with standard algorithms (ECDH on P-256 and AES-GCM through pointycastle), only to protect users' messages. App Store Connect asks about this on every upload:
- "Does your app use encryption?" Yes.
- "Does it qualify for any exemptions?" It uses standard encryption only to protect user data, which falls under the mass-market exemption (5D992.c).
- Apple may ask for the yearly self-classification report to the US BIS. Baiden Creatives files it once a year (a short email form). After the first answer, you can add `ITSAppUsesNonExemptEncryption` to `Info.plist` to stop the question on every build.

## 9. Publishing steps

**Google Play**
1. Play Console account (USD 25, once) as Baiden Creatives. New personal accounts must run a closed test with 12 testers for 14 days before production. An organization account (needs a D-U-N-S number) skips that.
2. Create app "BAID X", default language English (UK), App, Free.
3. Fill App content: privacy URL, app access (demo account), ads (No), content rating, target audience, data safety, government app (No), financial features (escrow/wallet: answer the questions truthfully).
4. Main store listing: texts and graphics above.
5. Release → Testing → Closed testing (or Production): upload `app-release.aab`. Accept Play App Signing; the upload key stays with you.
6. Every update: raise `version:` in `pubspec.yaml` (for example 1.0.1+2), run `flutter build appbundle --release` (or the Codemagic `android-release` workflow), upload the new `.aab`.

**App Store**
1. Apple Developer Program (USD 99 a year). An organization account needs a D-U-N-S number.
2. Certificates, IDs & Profiles → Identifiers → register `com.baidx.app`.
3. App Store Connect → My Apps → New app: BAID X, bundle ID `com.baidx.app`, SKU `baidx-ios`.
4. Build on a Mac with Xcode, or with Codemagic (`codemagic.yaml`, workflow `ios-release`), which uploads to TestFlight.
5. Fill App Privacy, age rating, pricing (Free), the listing and screenshots, the demo account and review notes, then Submit for Review.
