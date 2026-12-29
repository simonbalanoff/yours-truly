<h1 align="center">Yours Truly</h1>

<p align="center">A daily quote for iPhone, with color you can stir.</p>

<p align="center">
  <img src="showcase/rose.png" width="30%" alt="Rose theme showing the quote Give the next ten minutes to something you want to exist.">
  &nbsp;
  <img src="showcase/indigo.gif" width="30%" alt="The Indigo background swirls as the reader browses and saves a quote.">
  &nbsp;
  <img src="showcase/sage.png" width="30%" alt="Sage theme with a saved quote about noticing a good minute in a complicated week.">
</p>

<p align="center"><sub>iOS 17+ &nbsp;·&nbsp; SwiftUI &nbsp;·&nbsp; Metal &nbsp;·&nbsp; In development</sub></p>

## A year of encouragement in one file

I wanted to give someone a year’s worth of small, personal reminders. With Yours Truly, you can write them in a text file, one per line, and give it to someone you care about. They can choose how often your words appear alongside the built-in quotes. At 25%, one in every four daily picks is yours. Browsing has its own shuffle, so it won’t change that rhythm.

Optional `From:` and `Emoji:` lines at the top of the file add a signature beneath each imported quote. The recipient sees the signature before importing and can adjust the mix anytime in Settings.

The app also works on its own. It opens straight to one of 420 original quotes across 14 topics. Use the arrows to browse, tap the heart to keep a favorite, or reopen the app to pick up where you left off.

Add the Daily Quote widget below the Lock Screen clock to see the quote you’re reading, including its signature when provided. The widget follows the arrows and returns to the daily rotation at local midnight. Tap it to read the full quote.

## Behind the motion

Drag in any direction and the colors curl around your finger, then slowly settle. The words stay still. The three palettes above are Rose, Indigo, and Sage. Each has a [dark appearance](showcase/night.png).

I adapted the WebGL ribbon shader from my Apple Wrapped project into a native Metal simulation. Two small textures pass motion and dye back and forth on a 144 × 288 grid. SwiftUI draws the text separately at full resolution, so the letters stay sharp as the colors move underneath.

The renderer requests 20 frames per second at rest and 60 during interaction. It pauses when the reader is covered or inactive, and when Reduce Motion or Low Power Mode is on.

## What stays private

Yours Truly works offline without accounts, analytics, or a backend. The app stores its copy of an imported collection and your favorites on the device, outside backups. You can switch back to the built-in quotes at any time or remove the collection without changing the original file.
