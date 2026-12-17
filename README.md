# Toddle Tweaks

A Chrome, Firefox and Safari extension that makes Toddle (web.toddleapp.com) faster and saner.

**Free and open source** under the [MIT License](LICENSE). Bug reports, ideas and pull requests are welcome in [Issues](https://github.com/Jotspot/toddle-tweaks/issues).

![Toddle Tweaks](store/images/chrome/promo-marquee-1400x560.png)

## Get it

> **Only tested at one school so far, and not affiliated with or endorsed by any school.** Schools set up Toddle differently, so some features may behave differently. If something looks off at your school, please [open an issue](https://github.com/Jotspot/toddle-tweaks/issues).

- **Chrome Web Store:** [Toddle Tweaks](https://chromewebstore.google.com/detail/toddle-tweaks/apaanjjkejkkekmbkgecnlbjmfdcgncg) (also works in Edge and Brave)
- **Firefox Add-ons:** [Toddle Tweaks](https://addons.mozilla.org/firefox/addon/toddle-tweaks/) (Firefox 128+)
- **Manual install:** grab the Chrome or Firefox zip from the [latest release](https://github.com/Jotspot/toddle-tweaks/releases/latest), then follow the steps below.

### Chrome, Edge, Brave (from a release zip)

1. Download `toddle-tweaks-chrome-<version>.zip` from the [latest release](https://github.com/Jotspot/toddle-tweaks/releases/latest) and unzip it somewhere you'll keep it (Chrome loads it from that folder).
2. Open `chrome://extensions` and turn on **Developer mode** (top right).
3. Click **Load unpacked** and pick the unzipped folder (the one with `manifest.json` in it).
4. Open (or reload) Toddle and visit your Toddle **home page** once so the extension can learn your classes.

To update, download the new zip, replace the folder's contents, and click ↻ on the extension card.

### Firefox 128+ (temporary, from a release zip)

Only needed for testing; for everyday use, [install it from Firefox Add-ons](https://addons.mozilla.org/firefox/addon/toddle-tweaks/) instead.

1. Download `toddle-tweaks-firefox-<version>.zip` from the [latest release](https://github.com/Jotspot/toddle-tweaks/releases/latest).
2. Open `about:debugging` → **This Firefox** → **Load Temporary Add-on…** and pick the zip.
3. Open (or reload) Toddle.

Firefox removes temporary add-ons when it restarts, because the release zip isn't signed by Mozilla.

### Safari on a Mac (self-built, updates itself)

Toddle Tweaks isn't on the Mac App Store, so you build it once on your own Mac and a small background job rebuilds it whenever a new release comes out. You need Xcode (from the App Store), Node.js and git.

1. Make sure you have an **Apple Development** certificate. A free Apple ID is enough. Check with:
   ```bash
   security find-identity -v -p codesigning
   ```
   If no `Apple Development: …` line shows up, open Xcode → **Settings → Accounts**, sign in, select your team, then **Manage Certificates → + → Apple Development**.
2. Run the installer in Terminal. No need to clone this repo. Either let it find your certificate:
   ```bash
   curl -fsSL https://raw.githubusercontent.com/Jotspot/toddle-tweaks/main/scripts/safari/install.sh | bash
   ```
   or pick one yourself, using the 40-character code at the start of its line in the list above:
   ```bash
   curl -fsSL https://raw.githubusercontent.com/Jotspot/toddle-tweaks/main/scripts/safari/install.sh | bash -s -- --team 0123456789ABCDEF0123456789ABCDEF01234567
   ```
   Either way it signs with that certificate directly, so Xcode doesn't need to be signed in. (A 10-character team ID, e.g. `--team ABCDE12345`, also works, but then Xcode does the signing and needs that team's Apple ID in Xcode → Settings → Accounts.) Already have a clone? `scripts/safari/install-updater.sh --team` does the same.
3. Open `~/Applications/Toddle Tweaks.app` once, then turn the extension on in **Safari → Settings → Extensions** and allow it on `web.toddleapp.com`.
   Using Safari profiles? Each profile has its own extensions and settings: turn it on in **Safari → Settings → Profiles →** *your profile* **→ Extensions** too. If it's switched on in a profile but Toddle looks unchanged there (or its Settings page is blank), untick it and tick it again in that profile; the welcome page then opens there too.

It checks for a new release every day and at login, rebuilds, and shows a notification; restart Safari to use the new version. The log is in `~/Library/Application Support/Toddle Tweaks/update.log`. The updater keeps itself up to date too, so you never need to run the installer again. If Toddle Tweaks ever goes missing from Safari, run `~/Library/Application\ Support/Toddle\ Tweaks/update.sh --repair`. To stop the checks, run the one-liner with `bash -s -- --uninstall`.

No Xcode? Run the one-liner with `bash -s -- --prebuilt` to install the unsigned app attached to each release instead. Safari only runs it with **Develop → Allow Unsigned Extensions** turned on, and it switches that off every time Safari quits.

## Screenshots

| | |
|---|---|
| ![Before and after](store/images/chrome/screenshot-1-before-after.png) | ![A class page](store/images/chrome/screenshot-2-class.png) |
| **One switch, a whole new Toddle:** Classroom mode gives Toddle a clean Google Classroom layout | **Every class gets a proper home:** a banner, what's coming up and the latest posts, with Classwork and People one click away |
| ![Smart to-do](store/images/chrome/screenshot-3-todo.png) | ![Quick jump](store/images/chrome/screenshot-4-search.png) |
| **A to-do list that makes sense:** Missing, Today, Tomorrow, This week | **Jump anywhere:** Ctrl/⌘ + K searches every class and assignment |
| ![And much more](store/images/chrome/screenshot-5-more.png) | |
| **And much more:** readable course plans, a whole-week calendar, keyboard shortcuts, 50+ banners | |

_All screenshots use made-up example classes and people._

## Install from source (developers)

1. Clone this repo.
2. Open `chrome://extensions`, turn on **Developer mode**, click **Load unpacked** and pick the repo folder.
3. Open (or reload) Toddle.

After editing any file, hit the ↻ reload button on the extension card, then reload Toddle. For Firefox, run `node scripts/build.mjs` and load `dist/firefox/manifest.json` from `about:debugging`.

## What it does

### Speed
- **Instant page snapshots.** Toddle downloads and parses ~60 MB of JavaScript on every load. While that happens, Toddle Tweaks shows your last view of the page right away, with a small “Cached view · loading live Toddle…” pill, then fades to the real page. Click something on the snapshot and it gets clicked for you once Toddle is ready.
- **GraphQL cache.** Config-type queries (preferences, configuration, course list, grade details, LTI settings…) are served from a local cache instantly and refreshed in the background for next time. Anything about assignments, submissions, notifications, etc. is never cached. Any change you make (a mutation) clears the volatile cache.
- **Turbo cache** (off by default): caches almost every query. Fastest, but a page can be one visit out of date.
- **Skip the marketing site.** toddleapp.com redirects straight to the web app.
- **Tracker blocking.** Sentry, Google Analytics, HubSpot, Facebook/Reddit/Twitter pixels, Mixpanel, etc. Optional: hide the Intercom chat bubble.

### Smart to-do
Toddle's “Pending” list is every assignment since August, oldest first. 54 of 80 of them were in-class items that can never be turned in. The smart to-do:
- Groups work by **Missing → Today → Tomorrow → This week → Next week → Later → No due date**.
- Treats past **“submission not required”** items as done (“Auto-done”), so they don't bury real work.
- Tags **Quiz / Test / Summative**, **Turn in** (needs a submission) and **New** (posted in the last 3 days).
- The checkbox marks an in-class item as done in Toddle itself, with an Undo note (nothing is sent until the note closes). Work that needs turning in is finished on Toddle. Filter by class, too.
- Shows up on the classic home page (replacing “Assignments and deadlines”), as the To-do page in Classroom mode, with **Alt+T**, and in the toolbar popup with a badge count.
- Sort by smart buckets, due date (either direction), recently assigned, class, type (tests first) or A–Z.
- **Bulk “Mark as done” in Toddle:** under *Done → Auto-done*, a button marks every past “no submission needed” item as done in Toddle. It makes the same call as Toddle's own “Mark as done” button (verified against it), never sends response text, refuses items that take a real submission, and asks first.

### Timetable, finals and attendance
- **Timetable** for the whole week (Monday to Friday) with your school's A/B/C/D days, blocks like A1 or B3, holidays, finals days, the class you're in now, and what's due in each class that day.
- **Export to Google Calendar**: every class meeting for the semester or the year as an .ics file, written out one by one so holidays and late starts are right, with import steps for Google, Apple and Outlook.
- **Finals**: about 45 days before exams (adjustable) a Finals page appears in the menu with a day count, the exam schedule found from your school's bell schedule, and what's due before finals. Rename a final or mark a class as having none; dates can also be set by hand.
- **Workload heatmap**: your week coloured by how much is due, on the Calendar by default (Timetable, Home, To-do and the menu are options), with a six-week view and insights you can pick.
- **Attendance**: your percentage, a breakdown, the year at a glance, every class, and each period you weren't marked present.
- **Next class** in the top bar (off by default).
- In regular Toddle these open over the page from Ctrl/⌘ + K or the shortcuts.

### Google Classroom mode
Turn it on in the popup. Toddle gets wrapped in a Classroom-style shell, drawn at document_start from cached data, so the old Toddle UI never flashes:
- **Top bar + drawer**: Home, Calendar, To-do, your classes (with teachers), and the school pages (announcements, school calendar, timetable, attendance, policies).
- **Home**: Classroom cards that use Google Classroom's own banner illustrations (picked by subject, changeable via ⋮ → Change theme), teacher photos from Toddle, and what's due soon. Drag cards to reorder them, and hide ones you don't need.
- **Class pages**: Stream (announcements + “posted a new assignment”, an All / Announcements / Classwork posts filter, Upcoming box), Classwork (grouped by unit like Classroom topics; click a row to expand its instructions), People (teachers + classmates with photos), a Classroom-style Course plan (topics, folders, links, your assignment status, search), and Toddle's Portfolio.
- **To-do** (Assigned / Missing / Done) and a week **Calendar** of due work.
- Toddle pages without a Classroom equivalent (assignment pages, attendance, school announcements…) show inside the shell, restyled. Assignment pages get Classroom's coloured title and “Your work” card.
- Notifications: the bell opens Toddle's notification panel on the right.
- The avatar menu → “Switch to classic Toddle” turns it off.

### Handy extras (each one can be switched off)
- **Settings page**, grouped by what each setting is for, with previews where they help: popup → “All settings & previews”, the drawer's “Toddle Tweaks settings”, or `g` `s`.
- **Quick jump**: Ctrl/⌘ + K searches every class, assignment, page, action and setting, with the class you're in now first.
- **Keyboard shortcuts**: `g h` home, `g t` to-do, `g c` calendar, `g w` timetable, `g a` attendance, `g f` finals, `g 1`–`g 9` a class, `[` / `]` a class's sections, `{` / `}` previous or next class, `g s` settings, `?` for help.
- **Tab badge**: “(3) …” in the tab title = missing + due today/tomorrow.
- **Relative due dates** on assignment pages (“· in 4 days”).
- **Export to calendar**: Calendar page → “Export to calendar (.ics)” for Google/Apple/Outlook, with a reminder 12 hours before each due date.
- **Advanced class settings** (bottom of a card's ⋮ menu): rename a class, add a section line, pick which teacher is shown (or type one), hide it, or restore the original. Only changes what you see.
- **Take a tour** of Classroom mode from the menu, the account card or the home page.
- **Smarter Classwork**: “Smart (what needs you first)” order (Missing → next 7 days → later → no due date → done & past), status pills (Missing / Turned in / Graded) and the item type on every row.
- **Faster course plans**: cached and shown instantly, refreshed in the background.

### Small things
- **Middle-click / Ctrl-click** class cards and assignment cards to open them in a new tab (Toddle uses clickable `<div>`s, so this normally doesn't work).

## Releasing

```
node scripts/build.mjs          # dist/toddle-tweaks-chrome-<v>.zip and dist/toddle-tweaks-firefox-<v>.zip
node scripts/render-promo.mjs   # store/images/chrome/* and store/images/firefox/* (demo data, no real accounts)
npx web-ext lint -s dist/firefox
```

- Bump `version` in `manifest.json` (and add a line to `CHANGELOG.md`) before each upload.
- GitHub release: `gh release create v<version> dist/toddle-tweaks-chrome-<version>.zip dist/toddle-tweaks-firefox-<version>.zip --title "Toddle Tweaks <version>" --notes "…"`
- Store builds strip the developer-only reload hooks (`// @dev-start … // @dev-end`).
- Firefox build: MV3 with `background.scripts`, `options_ui`, gecko id `toddle-tweaks@toddletweaks.app`, Firefox 128+, `data_collection_permissions: none`.
- Listing text, permission justifications, reviewer notes and the data-use answers are in `store/LISTING.md`. The privacy policy is `docs/privacy-policy.html`, published by GitHub Pages at https://jotspot.github.io/toddle-tweaks/privacy-policy.html (the `docs/` folder is the project site).
- Promo images are rendered from `store/promo/*.html`, which run the real extension UI with made-up classes and people.

## How it works

| File | World | When | Job |
|---|---|---|---|
| `src/page-hook.js` | page (MAIN) | document_start | Wraps `fetch`: GraphQL cache, records Toddle's task filters, learns “Mark as done” |
| `src/common.js`, `src/boot.js` | isolated | document_start | Settings, theme classes, instant snapshot overlay |
| `src/api.js` | isolated | document_start | Calls Toddle's GraphQL with your existing session token |
| `src/snapshot.js` | isolated | document_start | Saves a snapshot of each page once it settles |
| `src/todo.js` | isolated | document_start | Categorising + rendering the smart to-do |
| `src/gc/*.js` | isolated | document_start | Classroom shell, themes, home, class pages, to-do, calendar |
| `src/classroom.js` | isolated | idle | Classic-mode home smart to-do panel |
| `src/app.js` | isolated | document_start | Mounting, FAB, new-tab links, shortcuts, popup messages |
| `background.js` | service worker | | Tracker rulesets, toolbar badge |

Everything is stored locally (page IndexedDB `toddle-tweaks`, localStorage keys prefixed `tt:`, `chrome.storage`). Nothing is sent anywhere except Toddle's own API.

## License

[MIT](LICENSE) © 2026 Jamie Perry. Toddle Tweaks is an independent project and is not affiliated with Toddle or Google.
