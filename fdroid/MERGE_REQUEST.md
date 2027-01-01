# New app: Weltraumschlacht

(Der Titel des Merge Requests ist die Zeile oben, der Text beginnt unter dem Strich. Er folgt F-Droids Vorlage `Default.md`; ohne sie wird der Antrag geschlossen. Das eine offene Kästchen ist Absicht, die Begründung steht darunter.)

---

## Abstract for new app inclusion

### Please introduce the functions and usage of your app in summary, and also attach some screenshots.

Weltraumschlacht ("space battle") is a turn-based strategy game: starting from one home star, conquer and develop the stars around it and send out fleets. All players give their orders at the same time, then the round is played out. It can be played alone against computer players, by up to four players on one device, or online, live or with up to seven days for each round, without an account. There are two sets of rules, nine short exercises and an illustrated manual in the app. English and German.

Screenshots: https://github.com/chrbayer/wrs/tree/flutter/fastlane/metadata/android/en-US/images/phoneScreenshots

### Please elaborate why you wrote this app. Please highlight the unique functions it provides over other similar apps in F-Droid.

I wanted a short game of conquest for the phone that can also be played with friends who are not online at the same time. As everybody plans at once, nobody waits for the turns of the others. Several people can play one game asynchronously, the server for that is free software too (AGPL-3.0, in the same repository) and can be hosted by anybody with one container. The app suggests a public server and lets the user enter any other.

### Things to know

- Reproducible build with one APK per ABI, set up like in `com.chrbayer.mathe_trainer`.
- No Google services, no advertising, no tracking. Notifications use UnifiedPush or a periodic check. Playing alone needs no network.
- The app was written with the help of an AI assistant (Claude).
- The shared parts of this game and another one of mine (Fogfront) are a git submodule, `frame`.
- The title music was generated with Stable Audio 3 Medium by Stability AI; the app says so on its license page. All other sounds and pictures are computed by programs in the repository. If the music is a problem, I can replace it.
- `usesCleartextTraffic` is set for servers in the own network without a certificate. The public server uses https.
- The camera permission is only for scanning the QR code of an invitation; a code can be typed instead.

## Checklist

### Policy

**Please check if the app meets all the policies before opening the MR**

* [x] The app complies with the [inclusion policy](https://f-droid.org/docs/Inclusion_Policy). **We require the app the be actively maintained for at least 6 month in public.** If the exceptions apply here, please declare that.

  **Exception declared:** the repository has been public since 1 January 2027 only. I have been maintaining another app on F-Droid, `com.chrbayer.mathe_trainer` (!48790), and ask for the exception "The author has been maintaining other apps on F-Droid".

* [x] The original app author has been notified (and does not oppose the inclusion). If you are not the author, please paste the link of the reply from the author.

  I am the author.

* [x] The upstream app source code repo contains the app metadata in a [Fastlane](https://gitlab.com/snippets/1895688) or [Triple-T](https://gitlab.com/snippets/1901490) folder structure. The summary and description must be included and images, icon, and changelog should also be provided for better user experience. The `en-US` locale must be included.

### Docs

* [x] Please read [the guide](https://gitlab.com/fdroid/fdroiddata/-/blob/master/CONTRIBUTING.md) first if this is your first contribution.
* [x] Please make sure your metadata follows the best practice in [our templates](https://gitlab.com/fdroid/fdroiddata/tree/master/templates).
* [x] Please read the [Build Metadata Reference](https://f-droid.org/docs/Build_Metadata_Reference/) and make sure your metadata is valid.
* [x] Please read the [Quick Start Guide](https://f-droid.org/en/docs/Submitting_to_F-Droid_Quick_Start_Guide/).

### Merge Request Setup

* [x] The title of this merge request should follow "New app: app name" format.
* [x] Please make sure your fdroiddata fork is public and your branch is not protected. See <https://docs.gitlab.com/user/project/repository/branches/protected/>.
* [x] Please read [our Git guide](https://gitlab.com/fdroid/wiki/-/wikis/Tips-for-fdroiddata-contributors/Git-Usage) if you don't know how to rebase your branch. Don't rebase your branch if there is no conflict.
* [x] All related [fdroiddata](https://gitlab.com/fdroid/fdroiddata/issues) and [RFP issues](https://gitlab.com/fdroid/rfp/issues) have been referenced in this merge request
* [x] Please only submit one app in one MR.

### Metadata

* [x] Metadata must be put in `metadata/<applicationId>.yml`.
* [x] Metadata must be a valid YAML file.
* [x] Metadata must use LF as line ending.
* [x] Don't add summary/description/changelog/images or anything that should be provided in upstream repo. Please check the Changes tab to make sure there is no other unrelated files added in the MR.
* [x] Releases are tagged and auto update is enabled unless there is a special reason.
* [x] There is an issue tracker and contact info of the author so that we can report bugs and contact the author.
* [x] An AuthorName must be added. It doesn't need to be the real name.
* [ ] External repos are added as git submodules instead of srclibs. You can update git submodules without opening an MR in this repo and the submodule is covered by our scanner.

  Flutter comes from the `flutter` srclib; the version is pinned in `.flutter-version` and checked out in `prebuild`, as in `com.chrbayer.mathe_trainer`.

* [x] Enable [Reproducible Builds](https://f-droid.org/docs/Reproducible_Builds). We'll use your signature for improved security/reliability, also allowing users to switch between different channels. Do note that if you don't enable reproducible build then the apk will be signed with our key so you can't enable it later. If you can't enable this, please add the reasons here.
* [x] Setup abi split if the APK is large and the splitted ones can be much smaller.
* [x] Only the latest versions should be kept in the metadata before it's merged. If you update the metadata, please replace the old versions with the new ones.
* [x] Don't add any disabled versions in the metadata.
* [x] The `commit` field should be the full hash. Please don't use tag or branch in commit.
* [x] Choose exact categories from the [list](https://gitlab.com/fdroid/fdroiddata/-/blob/master/config/categories.yml). **Please avoid those wide categories if possible.** They'll be removed in the future.

### Pipeline

**Please check the pipelines and the reports.**

* [x] All pipelines should pass.
* [x] All warnings and errors in the Reports tab should be fixed or explained.
* [x] F-Droid CI runners are under GitLab's FOSS program, so there's no need for you to pay for any CI time. If Gitlab starts asking for phone numbers or credit cards don't submit anything, just leave a note in the MR so we know we need to trigger the CI.

/label ~"New App"
