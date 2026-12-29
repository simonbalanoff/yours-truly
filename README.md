<p align="center">
  <img src="showcase/icon.png" width="84" alt="">
</p>
<h1 align="center">Yours Truly</h1>
<p align="center"><strong>Daily quotes and personal notes for iPhone.</strong><br>
Mix 420 original quotes with words from someone you know.</p>
<p align="center">
  <a href="https://simonbalanoff.github.io/yours-truly/">FAQ &amp; Support</a> &nbsp;·&nbsp;
  <a href="https://simonbalanoff.github.io/yours-truly/privacy.html">Privacy</a> &nbsp;·&nbsp;
  <a href="#under-the-hood">Under the hood</a>
</p>

<p align="center">
  <img src="showcase/sage.png" width="30%" alt="A personal note signed From Alex in the Sage theme">
  &nbsp;
  <img src="showcase/indigo.gif" width="30%" alt="The Indigo background moves under a touch as the reader browses and saves a quote">
  &nbsp;
  <img src="showcase/night.png" width="30%" alt="An evening reflection in dark mode">
</p>

<p align="center"><sub>iOS 17+ &nbsp; · &nbsp; SwiftUI &nbsp; · &nbsp; Metal &nbsp; · &nbsp; WidgetKit</sub></p>

## A year of notes in one file

I built Yours Truly because I wanted to give someone a year’s worth of little reminders without giving away every surprise on the first day.

You write one note per line in a text file. Add a name and an emoji if you like, then send the file however you normally would. The person who imports it sees the signature and the number of notes. The words stay hidden until they come up in the reader.

```text
From: Alex
Emoji: 💛

I saved you the window seat.
Call me after. I want to hear how it went.
Take the long way home with me today.
You’ve got this. I’ll bring the coffee.
```

The recipient chooses how often your notes appear. With built-in topics selected, **25%** means one personal note in every four daily picks. At **100%**, every pick comes from the file.

<p align="center">
  <img src="showcase/import.png" width="30%" alt="Choose a text file to import from Files">
  &nbsp;
  <img src="showcase/collection.png" width="30%" alt="Collection settings showing the sender and a 25 percent mix without revealing notes">
  &nbsp;
  <img src="showcase/topics.png" width="30%" alt="Four of fourteen built-in topics selected in the Rose theme">
</p>

## A quiet moment, every day

Pick from **14 topics**, from confidence to evening reflection. Use the arrows to browse, tap the heart to save a line, or drag a finger through the color behind it. The words stay still while the fluid curls and settles. Choose [Indigo](showcase/indigo.png), [Sage](showcase/sage.png), or [Rose](showcase/rose.png), each with a dark appearance.

The **Lock Screen widget** follows your selection, including the sender and emoji. Tap it to read the full note. Your choice survives a relaunch, and the daily rotation resumes at local midnight.

## Under the hood

| Component | Design decision |
| --- | --- |
| [Metal renderer](YoursTruly/Flow.swift) | Two 144 × 288 textures take turns carrying the fluid state. SwiftUI renders the type separately at full resolution. The renderer targets 60 fps during interaction and 20 at rest, and pauses for Reduce Motion or Low Power Mode. |
| [Daily rotation](Shared/DailyPlan.swift) | The app and widget use the same calendar-based schedule. A separate shuffle lets you browse without changing tomorrow’s schedule. |
| [WidgetKit](Widget/DailyWidget.swift) | The widget prepares 14 days of entries from a local App Group, so the schedule can advance while the app is closed. iOS controls refresh timing. |
| [Local storage](YoursTruly/Store.swift) | Protected files hold the collection, preferences, and favorites. The widget gets eligible previews and the schedule. Both stores are excluded from backups. |

Yours Truly works offline. No account, ads, tracking, or backend.

<p align="center"><a href="AppStore/Preview.png">App Store gallery</a> &nbsp;·&nbsp; <a href="Tests/ReadingTests.swift">Rotation and import tests</a> &nbsp;·&nbsp; <a href="Tools/validate.py">Quote validation</a></p>
