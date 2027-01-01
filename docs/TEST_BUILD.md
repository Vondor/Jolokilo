# The test build: Jolokilo on your phone

Testers get the app from Google Play's internal test ([`GOOGLE_PLAY.md`](GOOGLE_PLAY.md)). This page is about the older way without Google Play: a test version that GitHub builds only when somebody asks for it. On the phone it is called **Jolokilo Test**. It is kept for 14 days. This page says how it gets onto a phone from a Linux computer, how to update it, and what to try first.

**Please read this first:** if you remove the app from the phone, **your training is gone with it**. Before you remove it, back it up: More → Backup → A folder on this phone. The backups stay on the phone when the app goes, and the app can get everything back from them.

## Once: get the computer and the phone ready

1. On the computer: install the programs `gh` and `adb` (on Kubuntu: `sudo apt install gh adb`) and sign in with `gh auth login`.
2. On the phone: open Settings → About phone and tap "Build number" seven times. Then switch on "USB debugging" in the new menu "Developer options". The names differ a little from phone to phone.
3. Connect the phone with a cable. It asks whether it should trust this computer: say yes.

## Put the app on the phone, and update it later

First make a build of what is on `main` now, and wait until it is done (about 10 minutes):

```sh
gh workflow run test-build.yml -R Vondor/Jolokilo --ref main
```

Then the same three commands every time:

```sh
run=$(gh run list -R Vondor/Jolokilo -w test-build.yml -b main -s success -L 20 --json databaseId,event -q 'map(select(.event != "pull_request"))[0].databaseId')
gh run download "$run" -R Vondor/Jolokilo -n jolokilo-test-build -D ~/jolokilo-test/"$run"
adb push ~/jolokilo-test/"$run"/*.apk /sdcard/Download/
```

Every version gets a folder of its own on the computer, named after the run that made it.

Then on the phone:

1. Open the phone's file app, then the folder **Download**, and tap `jolokilo-test-….apk`. With several files, take the one with the highest number.
2. The first time, the phone asks whether this file app may install apps. Allow it, go back and tap the file again. If the phone warns that it does not know the app, choose to install it anyway.
3. Tap **Install**, or **Update** if the app is already there. **An update keeps all your training.** Don't remove the old version first.

The file goes into the Download folder instead of straight into the phone (`adb install`), because some phones allow that only with an account of their maker.

You can switch "USB debugging" off again afterwards. Which build you have is written at the bottom of the app's own page More → Settings, for example `0.261229.19-test`.

## If something does not work

| What you see | What to do |
|---|---|
| `no artifact matches any of the names` or `no valid artifacts found` | The newest build is older than 14 days. Make a new one: `gh workflow run test-build.yml -R Vondor/Jolokilo --ref main`, and try again after about 10 minutes. |
| `file exists` | You already have the newest build on the computer. Go on with the third command. |
| `no devices/emulators found` or `unauthorized` | Look at the phone: it waits for your OK. Otherwise unplug the cable and plug it in again. |
| The phone says the app was not installed | The app on the phone was signed with another key, or it is newer. **Don't remove it before the app says "Backed up"** (More → Backup). |

## Move to the version from the store

The store version is an app of its own, called **Jolokilo**. It stands on the phone beside **Jolokilo Test** and doesn't see what is stored there. A backup takes everything over: plans, workouts, your own exercises, cardio, body weight, the bin and your settings. It takes about five minutes. Nothing is deleted on the way, so you can stop at any time.

Finish an open workout first. The words in **bold** are on the screen; the buttons of Android's own window can be called a little differently on your phone.

**1. In Jolokilo Test: make the backup**

1. Tap **More**, then **Backup**, then **A folder on this phone**.
2. Android's window opens. Tap **Create new folder** (or the folder with a plus at the top), type `Jolokilo` and tap **OK**. The new folder then opens by itself; "No items" is right.
3. Tap **Use this folder** at the bottom, then **Allow**.
4. Wait until the app says **Backed up**.

If the backup is on already, tap **Back up now** instead and remember the name of the folder.

**2. In Jolokilo: get it back**

1. Install Jolokilo from Google Play ([`GOOGLE_PLAY.md`](GOOGLE_PLAY.md)) and open it. Don't make a plan.
2. On the first page tap **I have a backup**, then **A folder on this phone**.
3. In Android's window tap the folder `Jolokilo`. A file whose name starts with "jolokilo" is in it. Tap **Use this folder**, then **Allow**.
4. The newest backup is chosen already. Tap **Use this backup**.
5. The app says **Everything is back**. Tap **Yes, turn backup on**.
6. Tap **More**, then **Backup**. It has to say **Backed up**.

If you made a plan in Jolokilo before that, the way is **More**, **Backup**, **Get a backup back**. The app then asks before it replaces what you made.

**3. Compare**

Open both apps and look at **Past workouts** and **Plans and folders**. Both have to show the same.

**4. Go on in Jolokilo only**

1. From now on log everything in Jolokilo. What you log in Jolokilo Test after the backup doesn't come over by itself.
2. In Jolokilo Test tap **More**, **Backup**, **Turn backup off**, and once more **Turn backup off**. The files stay in the folder.
3. Keep Jolokilo Test for a week or two. Then remove it like any other app. The training in Jolokilo and the backups in the folder stay.

**If both apps use the folder for a while,** nothing gets mixed up. Each one deletes only its own old backups and offers its own newest one. Those of the other app stay in the list and say "From another phone, or from before you got a backup back". The backups of Jolokilo Test stay in the folder until you delete them yourself.

## What to try first (tester round 1)

Fifteen points, in this order. If something is wrong or feels odd, write down the number of the point and what you saw; a photo of the screen helps.

1. **First start.** Open the app. Is it clear what you can do first?
2. **Make a plan.** Tap "Make my first plan" and take one of the ready plans, for example "Full body". Then tap the folder at the top right of "Train", open the plan and look at the picture of the muscles.
3. **Change the plan.** Tap "Change plan". Hold an exercise and drag it up. Tap one, enter a weight and tap "Save". Tap another one, take it out with the bin at the top right, and tap "Undo".
4. **Your own exercise.** On the same page tap "Add exercise", then "My exercise is missing", and add one the list does not have.
5. **Start a workout.** Tap "Start workout". If the plan has no weight yet, enter it. Save your first set. Can you do it with one hand?
6. **Same again.** Do the next set with the big button "Same again". Are the numbers on it the right ones?
7. **Correct a set.** Tap a set you saved, change it, tap "Add a note", and then "Save change".
8. **Rest.** The rest starts by itself after a set. The first time, the app may ask whether you want a signal: tap "Yes, tell me". Is the rest time easy to read? Try "+ 30 s".
9. **Rest with the phone locked.** Lock the phone and put it in your pocket. Do you feel it when the rest is over, and in time?
10. **Another order.** Tap "Next exercise" in the middle, choose another one, then come back the same way. Is everything still there?
11. **Stop halfway.** Close the app during a workout and open it again. Tap "Continue". Can you go on where you were?
12. **Finish.** After the last set tap "Finish workout"; to stop earlier, tap the cross at the top right first. Do the minutes and the number of sets fit?
13. **The second time.** Start the same plan again, on another day if you can. Do you see what you did last time?
14. **Light, dark, language.** Try both looks and all three languages under More → Settings. Is any text cut off or hard to read?
15. **Save as a file.** More → My data → "Save as a file". Afterwards, install the next test build over this one and check that your workouts are still there.

## The test key, for the record

Android takes an update only if it is signed with the same key as the app on the phone. The maintainer made this key himself and stored it on 2026-12-29 as two secrets of the repository; nothing is left to do. The key is kept in a folder on his computer, with a backup copy. It never goes into the repository, an issue or a chat.

This is how it was made, for the case that a new one is ever needed. `keytool` comes with Java (on Kubuntu: `sudo apt install default-jre-headless`). Open a terminal in the folder where the key is to be kept, and run the commands one after the other, not all at once: the first asks for a new password, twice, and the last one for the same password.

```sh
keytool -genkeypair -storetype PKCS12 -keystore jolokilo-test.p12 -alias jolokilo-test -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Jolokilo test build"
base64 -w0 jolokilo-test.p12 | gh secret set JOLOKILO_TEST_KEYSTORE_BASE64 -R Vondor/Jolokilo
gh secret set JOLOKILO_TEST_KEYSTORE_PASSWORD -R Vondor/Jolokilo
```

**Keep `jolokilo-test.p12` and the password in a safe place.** If they are lost, no later build can update the app on the phone. The release in the store gets another key.

## How it works, for developers

[`test-build.yml`](../.github/workflows/test-build.yml) runs only when it is started by hand, and only for `main`, never for a pull request:

1. It builds the app twice: as it is now, and as it was one merge earlier. Android's version code is the date and the counter of the build version (`tools/version-code.sh`), so it rises with every merge. Both get the id `io.github.vondor.jolokilo.test` and the name "Jolokilo Test" from `tools/test-build/`, which only this workflow puts into Gradle's folder `init.d` (a pull request that changes how builds are made only checks that both are still right); every other build is the app of the store, `de.serpentsoftware.jolokilo`. The id of the test build never changes, whatever happens to the other one: a phone would take a build with another id for another app, without the training. A test in `tools/test_play_bundle.py` watches over both ids.
2. A separate job signs both with the test key. It builds nothing, and it is the only one that gets the key.
3. `tools/check_apk.py` and `tools/check_test_build.py` look into the file: permissions, backup, the right key, no debug key, the id and name of the test build, a higher version code.
4. `tools/check_update.py` installs the earlier build on an emulator, puts made-up rows into every table (a plan, workouts, body data, tests, settings and so on), installs the new one over it and compares all columns of these rows. It does not compare the app's own list of exercises, and fails if the database has a table that the check does not know.
5. Only if all of that passed is there a build for phones, `jolokilo-test-build`. What the other artifacts hold (`not-for-phones-…`) is unchecked and gone after a day.

A pull request that changes the layout of the database tries step 4 before the merge, on Android 7 and 16: [`ci.yml`](../.github/workflows/ci.yml) builds the app from `main`, signs both with a key made for that one run, and installs the new one over the old one.

The way from the test build into the store version is tried out in [`ci.yml`](../.github/workflows/ci.yml), for pull requests that change the backup, the ids or how the data is stored: `tools/check_move_to_store.py` puts eight weeks of made-up training into a test build, moves it as described above into a store version with another key, compares every row, and removes the test build. It runs on Android 16. With `--all` it also compares what the pages say and lets both apps use the same folder; that passed on Android 7 and 16 on 2026-12-30.

Without the key, the same steps run with a key made for that one run, and the last job says "No test key yet". From the first build somebody trains with, **every** change of the database is a migration with a copy and a test ([`DATA_FORMAT.md`](DATA_FORMAT.md)).
