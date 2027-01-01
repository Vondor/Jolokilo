# Google Play: how a build gets to the testers

After every merge that changes the app, GitHub builds it, signs it and puts it into the **internal test** on Google Play. The testers' phones then update by themselves, sometimes only after a while. Nothing goes from there to a wider test or to the public store by itself; that is always done by hand in the [Play Console](https://play.google.com/console).

The app is called **Jolokilo** there and has the id `de.serpentsoftware.jolokilo`, which can never change. It stands on the phone beside "Jolokilo Test" ([`TEST_BUILD.md`](TEST_BUILD.md)), an app of its own with its own data.

## The first version

The app has to exist in the Play Console, with the id above, and the service account needs its right there (below). Then the first version goes in by itself, like every later one. Until the app exists, every run says **"Google Play does not know … yet"** and stays green. Under **Testing → Internal testing → Testers** choose a list, and open the link shown there on the phone.

If Google ever refuses a first version from outside, do it by hand: open [the runs](https://github.com/Vondor/Jolokilo/actions/workflows/play.yml), then the newest one, and download `jolokilo-google-play` at the bottom of its page. Unpack it; inside is `jolokilo-<version>.aab`, there for 30 days. In the Play Console choose **Testing → Internal testing → Create new release**, let Google make the key for the installed app ("Play App Signing"), upload the `.aab` and release it.

## A build in between

**Actions → Google Play → Run workflow**, branch `main`. It builds and signs, and the file is in the run. It goes to Google Play only if "Put it into the internal test, too" is ticked.

## If a run is red

Its last lines say why. Nothing reached the testers then.

| What it says | What to do |
|---|---|
| `Nothing was signed: …` | One of the secrets in the environment `play` is missing, damaged or belongs to another app. Store it again and choose "Re-run failed jobs". |
| `PROBLEM …` | The bundle is not what it has to be, for example it asks for a new permission. This needs a change in the code. |
| `… already has a newer version` | Somebody started an old run again. Nothing to do. |
| `Google Play refused …` | The rest of the line is Google's reason. If Google is just reviewing a change of the app, wait for the end of the review and choose "Re-run failed jobs". |
| `Google did not answer` | Try "Re-run failed jobs" later. |

A yellow note **"as a draft"** is no error: as long as the app's set-up in the Play Console is not finished, Google takes a version only as a draft. Release it there under **Internal testing** with one click, and finish the set-up.

An upload also sends other changes of this app that wait in the Play Console, so leave nothing half-finished there.

## Data safety form

In the Play Console under **App content → Data safety**. The backup into the user's own Nextcloud (D-066) is the first thing with which the app sends data over the internet, so the answers have to be looked at again **before** a version with it goes further than the internal test. Google also wants a link to the [privacy policy](PRIVACY.md).

**What Google says,** read on 2027-01-01 in [Provide information for Google Play's Data safety section](https://support.google.com/googleplay/android-developer/answer/10787469), in our words:

- Section "Data collection": data is collected when the app sends it off the phone. Two things don't count: what stays on the phone, and what is encrypted from end to end so that nobody in between can read it.
- Section "Data sharing": data is shared when it goes to a third party. It need not be declared as shared if the user starts it and can expect it.
- Section "Frequently asked questions", "Completing the Data safety form": one question there is nearly our case, an app that lets users upload their data to Google Drive or Dropbox. It depends on how the app is built. Nothing has to be declared as collected if the user uploads straight to their own account, under that provider's terms and privacy policy, and the app never collects the data or gets at it. Google writes "the app", not "the developer", and doesn't mention a server people run themselves or an upload that runs by itself.

**Recommended answers.** This is our reading, not a certain one, and no legal advice: the backup goes straight to the user's own account, but the app makes and sends it by itself after each workout. **The maintainer decided for these answers** on 2027-01-01 (Q-014). Before the app goes further than the internal test, they are looked at once more:

| Question | Answer | Why |
|---|---|---|
| Does your app collect or share any of the required user data types? | **No** | The phone sends the backup straight to the server the user typed in, under that server's rules. We get nothing and can't get at it. |
| Encrypted in transit? A way to ask for deletion? Which data types? | not asked after "No" | If asked all the same: always https; the user deletes the files in their own Nextcloud. |
| Privacy policy | [`PRIVACY.md`](PRIVACY.md) | Needed in any case. |

**The careful alternative,** if the maintainer would rather declare too much, or Google sees it differently:

| Question | Answer |
|---|---|
| Does your app collect or share …? | Yes, collected, not shared: the user starts the transfer and it goes where they said |
| Data types | "Health and fitness": fitness info (workouts) and health info (body weight, body fat, measurements). Google's page does not say where body measurements belong. "App activity", other user-generated content: plans, own exercises, notes |
| Required or optional? | Optional: it is off until the user turns it on |
| Purpose | App functionality |
| Encrypted in transit? | Yes |
| Can users ask for deletion? | They delete the files themselves in their Nextcloud; we have none |

"No" is shown in the store as "No data collected" and "No data shared with third parties", which is true of us but could surprise somebody who sees the backup. The store text should therefore say that a backup goes into the user's own Nextcloud only if they set it up.

## What is where

| What | Where |
|---|---|
| Upload key and its password, the access to Google Play | Five secrets in the environment `play` of this repository. Only a run on `main` gets them, and only its job "Sign and upload". The maintainer keeps the key file and a backup copy. |
| Fingerprint of the upload key (no secret) | [`play.yml`](../.github/workflows/play.yml). Another key is refused. |
| Key that phones check | At Google (Play App Signing); it never leaves Google. |
| Test key of "Jolokilo Test" | Another key, see [`TEST_BUILD.md`](TEST_BUILD.md). |

## If the key is lost or stolen

The upload key only proves to Google that a bundle comes from us. Phones never see it, so **nobody loses the app or any data** in either case.

- **Lost:** make a new key and ask Google for an "upload key reset" in the Play Console (**App integrity**). Then store the new key in the environment `play` and put its fingerprint into `play.yml`. Until Google has accepted it, there are no new versions.
- **Stolen:** the same, at once. The key alone is not enough to upload: that also needs access to the app in Google Play.
- **The access to Google Play is stolen:** delete its key in the Google Cloud Console, make a new one and store it. Give it only this app and only the right to release to testing tracks (**Users and permissions**). Look in the Play Console for a version we did not make.

## How it works, for developers

[`play.yml`](../.github/workflows/play.yml) runs only for commits on `main`, never for a pull request:

1. **Build** makes the bundle (`.aab`) without any signature and without a secret. Version and version code are those of the test build (D-004, `tools/version-code.sh`).
2. **Sign and upload** runs on another computer, builds nothing and runs no code of the app or its packages. `tools/ci-sign-play-bundle.sh` signs only with the key of the known fingerprint. `tools/check_play_bundle.py` then looks into the signed file: one signature, the right key, no debug key, the id, the name and the version, the permissions (only the listed ones, no advertising id), no unencrypted connections, no backup by Android, the licences.
3. `tools/play_upload.py` puts it into the internal test through Google's own interface, without a third-party action. It repeats nothing that is there already and never replaces a newer version by an older one.

The build adds the files that make error reports in the Play Console readable by itself. Uploads run one after the other. If several merges wait, only the newest is built; it holds the others.

Nothing here installs the new version over the one before. `ci.yml` tries that before the merge, for every pull request that changes the layout of the database. Before a version goes further than the internal test, also start `test-build.yml` by hand: it tries the update for what is on `main`.

A pull request that changes how the bundle is made builds it too and checks it with a throwaway key (`tools/ci-try-play-bundle.sh`).
