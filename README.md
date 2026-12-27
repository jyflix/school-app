# Sundial

![Five phones showing a class register, a student's day, the first screen with eight people to pick from, the school bus on a map and a driver's day](docs/screens.png)

A school app for Android and iOS, built with Flutter. Students, parents, teachers and staff each get their own version of it.

The school day has its own sky. The sun rises at the first bell, sets at the last one, and sits where the day is now. Drag it to see any lesson. Every role's Today page starts there, and the sun's colour is only ever used for what is happening right now.

## Run it

You need Flutter 3.50 or newer.

```bash
flutter pub get
```

```bash
flutter run
```

To put it on an Android phone without a cable, build the file below, send it to the phone and open it there. It runs on Android 7 and newer. An iPhone needs a Mac with Xcode.

```bash
flutter build apk --release --target-platform android-arm,android-arm64
```

The file is `build/app/outputs/flutter-apk/app-release.apk`. It is about 24 MB and fits every Android phone. For the virtual phones on a computer, leave out `--target-platform` and what follows it.

The app opens on a made-up school, Larkfield, and asks who you are. Tap one of the eight people, then **Continue** and **Sign in**. The password is always `sundial`, and it is filled in for you.

| Role | Who you are |
| --- | --- |
| Student | Maya Fernandes, Grade 8B |
| Parent | Anita Fernandes, parent of Maya and Leo |
| Teacher | Samuel Okafor, science, class teacher of 8B |
| Principal | Dr Helen Cho |
| Accountant | Marcus Bell |
| Librarian | Ines Duarte |
| Driver | Tomasz Nowak, North loop |
| Front desk | Grace Mbeki |

What one person does, the others see. Hand in the science homework as Maya, then mark it as Mr Okafor. Ask to leave early as Anita, then open the gate as Grace. To switch person, tap your picture on the Today page and pick somebody else.

## What each role gets

| Role | Main features |
| --- | --- |
| Student | Lessons, homework, quizzes, flashcards, notes, a focus timer, questions to teachers, exams, report cards, badges, library, lunch and the bus |
| Parent | The child's day as it happens, attendance, marks, fees and receipts, the lunch wallet, the bus on a map, gate passes, meetings, permission slips and time off |
| Teacher | The register, setting and marking homework, the gradebook, quizzes, questions from students, merits, cover lessons, meetings and leave requests |
| Principal | Insights, the timetable, cover, people, admissions, exams, approvals, spending and payroll |
| Accountant | Bills, payments, reminders, spending, payroll and the money report |
| Librarian | Lending and returns, reserved and overdue books, fines and the catalogue |
| Driver | The run stop by stop, who is on board, the bus check and an emergency alert |
| Front desk | Visitors and badges, gate passes, late arrivals, the sick bay and admissions |

Everyone also has a calendar, a to-do list, chat, a noticeboard, polls, lost and found, an ID card, alerts, search, and light and dark looks.

## This is a demo

Everything runs on the phone, with no server behind it. To use it in a real school you would need to add:

- **A server.** All data is made up and saved on the device. Two phones do not see each other's changes.
- **Real sign-in.** The demo password opens every account.
- **Payments.** Paying a fee or topping up lunch money changes a number. No card is charged.
- **Bus tracking.** The bus follows the timetable along a drawn map. It does not use GPS.
- **Push notifications.** Alerts appear inside the app only.

Outside school hours the demo runs as if it were a school morning, so there is always something to see. Settings has a switch for real time.

## How it is put together

```
lib/
  core/       theme, motion, the sky, charts, and every shared widget
  data/       models, stores (the rules), the demo school, saving to the device
  app/        the list of features, navigation, the tab bar, the Today frame
  features/   one folder for each part of the app
```

- `lib/app/feature.dart` lists every feature and which roles can open it. The tab bar, the More page and search are all built from it.
- `lib/app/pages.dart` connects each feature to its page.
- Each store in `lib/data/stores/` holds one part of the school and checks its own rules, so a page cannot double-book a meeting or lend the same book twice. These are the classes to connect to a server.
- `lib/data/seed/` makes the demo school around today's date.
- `lib/core/figures/` draws the people on the first screen. They are code, not pictures, so they can look around and wave.
- `lib/core/motion/motion.dart` holds every duration and curve. When someone turns on reduced motion, on the phone or in Settings, the app stops moving.

## Tests

```bash
flutter test
```

The tests cover the rules in the stores, saving and loading, colour contrast, and the main actions in every area. `test/crawl/` opens every page as every role: on a phone, on a small phone, with large text in the dark, on a tablet, with motion turned off, and left open overnight.

`test/crawl/steady_test.dart` presses the buttons on every page and looks at each frame that follows, so nothing jumps or vanishes from one frame to the next.

`test/crawl/wander_test.dart` taps, scrolls and types at random as every role and fails on any error. It takes 40 steps each. To walk further, or another way, give it other numbers:

```bash
STEPS=400 SEED=7 flutter test test/crawl/wander_test.dart
```

To save pictures of the pages while testing, name a folder:

```bash
SHOTS=/tmp/shots flutter test test/features
```

## Before you publish it

- Android release builds use the debug key until you add your own. Create `android/key.properties` (git ignores it) with these four lines:

  ```properties
  storeFile=/full/path/to/your.jks
  storePassword=...
  keyAlias=...
  keyPassword=...
  ```

- The app's id is `app.sundial.school_app` on Android and `app.sundial.schoolApp` on iOS. Change both to a name you own.
- The icon is drawn by `tool/make_icons.py`. Change its colours or shapes there and run it again.

## Fonts

Gabarito, Atkinson Hyperlegible Next and Kalam, all under the SIL Open Font License. The licences are in `assets/fonts/`.
