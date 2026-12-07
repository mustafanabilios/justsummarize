# Reply to App Review — version 3.0 (submission c4dfdc77-0ba3-4027-9665-312adbf11e05)

Paste the text below into App Store Connect → App Review → the message, then resubmit.

---

Hello,

Thank you for the review and the clear details. We have addressed both issues.

**Guideline 2.3.4 – App Preview**
We have removed the app preview from this version. The submission now includes screenshots only. Any future app preview will use only full-screen screen captures of the app, without device frames or framing.

**Guideline 2.1(a) – Sign in with Apple on iPad**
Sign in with Apple is optional in JustSummarize. It is only used to sync the user's own library through their iCloud Drive; the app has no server-side account and every feature works without signing in.

We have verified that the App ID has the Sign in with Apple capability and that the distribution profile and the signed build carry the com.apple.developer.applesignin entitlement. The failure appears when Sign in with Apple cannot complete on the device (for example, when no Apple Account is signed in and credentials are typed into the sheet).

In build [NEW BUILD NUMBER] we made sure this can never block access to the app:
- The sign-in page's secondary button now reads "Continue without an account" (it previously read "Not now").
- If Sign in with Apple fails for any reason, the page explains that every feature works without an account, shows the error code, and makes "Continue without an account" the main button. The person can try signing in again at any time from the You tab.

To review the app without an account: launch the app, go through the short introduction, and tap "Continue without an account". Full steps for every feature are in the App Review notes.

If Sign in with Apple still shows an error on your device, we would be grateful for the error code shown under the message, so we can investigate further.

Thank you,
Mustafa
