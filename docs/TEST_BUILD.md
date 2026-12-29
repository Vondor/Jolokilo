# The test build: Jolokilo on your phone

After every merge that changes the app, GitHub builds a test version by itself. It is kept for 14 days. This page says how it gets onto a phone from a Linux computer, how to update it, and what to try first.

**Please read this first:** if you remove the app from the phone, **your training is gone with it**. Before you remove it, save it: More → My data → Save as a file. The app can't read that file back in yet (that comes with M3), but you then still have everything you logged.

## Once: get the computer and the phone ready

1. On the computer: install the programs `gh` and `adb` (on Kubuntu: `sudo apt install gh adb`) and sign in with `gh auth login`.
2. On the phone: open Settings → About phone and tap "Build number" seven times. Then switch on "USB debugging" in the new menu "Developer options". The names differ a little from phone to phone.
3. Connect the phone with a cable. It asks whether it should trust this computer: say yes.

## Put the app on the phone, and update it later

The same four commands every time:

```sh
rm -f ~/jolokilo-test/*.apk
run=$(gh run list -R Vondor/Jolokilo -w test-build.yml -b main -s success -L 20 --json databaseId,event -q 'map(select(.event != "pull_request"))[0].databaseId')
gh run download "$run" -R Vondor/Jolokilo -n jolokilo-test-build -D ~/jolokilo-test
adb push ~/jolokilo-test/jolokilo-test-*.apk /sdcard/Download/
```

Then on the phone:

1. Open the phone's file app, then the folder **Download**, and tap `jolokilo-test-….apk`. With several files, take the one with the highest number.
2. The first time, the phone asks whether this file app may install apps. Allow it, go back and tap the file again. If the phone warns that it does not know the app, choose to install it anyway.
3. Tap **Install**, or **Update** if the app is already there. **An update keeps all your training.** Don't remove the old version first.

The file goes into the Download folder instead of straight into the phone (`adb install`), because some phones allow that only with an account of their maker.

You can switch "USB debugging" off again afterwards. Which build you have is written in the phone's settings under Apps → Jolokilo, for example `0.261229.19-test`.

## If something does not work

| What you see | What to do |
|---|---|
| `no artifact matches any of the names` or `no valid artifacts found` | There is no test key yet (see below), or the newest build is older than 14 days. Make a new one: `gh workflow run test-build.yml -R Vondor/Jolokilo --ref main`, and try again after about 20 minutes. |
| `no devices/emulators found` or `unauthorized` | Look at the phone: it waits for your OK. Otherwise unplug the cable and plug it in again. |
| The phone says the app was not installed | The app on the phone was signed with another key, or it is newer. **Don't remove it before you have saved your training as a file.** |

## What to try first (tester round 1)

Fifteen points, in this order. If something is wrong or feels odd, write down the number of the point and what you saw; a photo of the screen helps.

1. **First start.** Open the app. Is it clear what you can do first?
2. **Make a plan.** Take one of the ready plans, for example "Full body", and look at the picture of the muscles.
3. **Change the plan.** Tap "Change plan". Change a weight, move an exercise up, take one out, and tap "Undo".
4. **Your own exercise.** Add an exercise the list does not have.
5. **Start a workout.** Tap "Start workout" and save your first set. Can you do it with one hand?
6. **Same again.** Do the next set with the big button. Are the numbers on it the right ones?
7. **Correct a set.** Tap a set you saved, change it, and add a note.
8. **Rest.** Is the rest time easy to read? Try "+ 30 s".
9. **Rest with the phone locked.** Lock the phone and put it in your pocket. Do you feel it when the rest is over, and in time?
10. **Another order.** Go to another exercise in the middle, then come back. Is everything still there?
11. **Stop halfway.** Close the app during a workout and open it again. Can you go on where you were?
12. **Finish.** Tap "Finish workout". Do the minutes and the number of sets fit?
13. **The second time.** Start the same plan again. Do you see what you did last time?
14. **Light, dark, language.** Try both looks and all three languages under More → Settings. Is any text cut off or hard to read?
15. **Save as a file.** More → My data → "Save as a file". Afterwards, install the next test build over this one and check that your workouts are still there.

## Once: store the test key

Android takes an update only if it is signed with the same key as the app on the phone. The maintainer makes this key himself. Nobody else needs it, and it never goes into the repository, an issue or a chat.

```sh
keytool -genkeypair -storetype PKCS12 -keystore jolokilo-test.p12 -alias jolokilo-test -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Jolokilo test build"
base64 -w0 jolokilo-test.p12 | gh secret set JOLOKILO_TEST_KEYSTORE_BASE64 -R Vondor/Jolokilo
gh secret set JOLOKILO_TEST_KEYSTORE_PASSWORD -R Vondor/Jolokilo
gh workflow run test-build.yml -R Vondor/Jolokilo --ref main
```

`keytool` comes with Java (`sudo apt install default-jre-headless`). It asks for a new password; the third command asks for the same one again. The last command makes the first build.

**Keep `jolokilo-test.p12` and the password in a safe place.** If they are lost, no later build can update the app on the phone. The key is only for test builds; the release in the store gets another one.

## How it works, for developers

[`test-build.yml`](../.github/workflows/test-build.yml) runs only for commits on `main`, never for a pull request:

1. It builds the app twice: as it is now, and as it was one merge earlier. Android's version code is the date and the counter of the build version (`tools/version-code.sh`), so it rises with every merge.
2. A separate job signs both with the test key. It builds nothing, and it is the only one that gets the key.
3. `tools/check_apk.py` and `tools/check_test_build.py` look into the file: permissions, backup, the right key, no debug key, a higher version code.
4. `tools/check_update.py` installs the earlier build on an emulator, fills it with a made-up plan and workouts, installs the new one over it and compares every row.
5. Only if all of that passed is there a build for phones, `jolokilo-test-build`. What the other artifacts hold (`not-for-phones-…`) is unchecked and gone after a day.

Without the key, the same steps run with a key made for that one run, and the last job says "No test key yet". From the first build somebody trains with, **every** change of the database is a migration with a copy and a test ([`DATA_FORMAT.md`](DATA_FORMAT.md)).
