# Readingale

A menu bar app that reads Apple Books aloud in a natural voice and turns the pages itself.
Text recognition and speech both run on your Mac. No book text is sent anywhere.

## Install

Needs macOS 14 or later. The neural voice also needs Apple silicon.

Download it from [the website](https://aarishgilani.github.io/mac-reader/), or build it from source:

    bash install.sh

macOS blocks the first launch of the downloaded app. Click **Done**, then **Open Anyway** in System Settings →
Privacy & Security. The website has [every install step](https://aarishgilani.github.io/mac-reader/#install).

A welcome window then takes you through two permissions in System Settings → Privacy & Security, and the voice download:

- **Screen Recording**, to see the page. Readingale has to reopen after you allow it; the window does that for you.
- **Control of Books**, to turn the page.
  - macOS 27.3 or later: open **System & App Protection Override**, click **+**, add Readingale,
    pick **Choose Apps** (not the whole-Mac option) and add Books.
  - Earlier versions: turn on Readingale under **Accessibility**.

Running `install.sh` again rebuilds the app, and macOS then asks for both again.

## Use

Open a book in **page view, not scrolling view**, click the bird icon in the menu bar and press
**Read Apple Books**. The Books window may be covered by other windows, but it must be on the current
desktop and not minimised. If Books ignores the key while in the background, Readingale brings it forward.

**Read front window** reads whatever window is in front, once, without turning pages.

The bird stands on the page in the menu and steps right with each sentence, so its place is your place. Each neural voice
has its own colour. In the menu bar it opens its beak while reading and nods off when the sleep timer ends.

**Show the bird on the page** puts the bird on the book itself, on the first word of the sentence being read. It is off
until you turn it on. It goes along when you move the window, hides while you resize it or turn to another page, and never
gets in the way of a click. After the sleep timer it stays asleep on the last sentence, so you can find your place.

**Speed** sets how fast the voice talks. **Pause** sets the silence between sentences, from 0 to 1 second.
Both apply from the next sentence.

**Sleep timer** stops the reading after 15 to 90 minutes, at the end of a sentence and without turning the page.
Time spent paused does not count. It goes back to **Off** whenever reading ends.

## Voices

The neural voices are Kokoro-82M, in English. For other languages, pick an Apple voice; the better ones are
downloaded in System Settings → Accessibility → Spoken Content → System Voice → Manage Voices
(choose "Premium" or "Enhanced"), then reopen Readingale.

## Updates

Readingale looks at this repo's latest release once a day. When there is a new version, the button at the bottom of the
menu says so, and installs it with [Sparkle](https://sparkle-project.org). Every step, and any error, shows in the menu.
Turn off **Check for updates every day** to stop it looking. A copy built from source is updated by running `install.sh` again.

## Remove

Quit Readingale, then delete:

- `Readingale.app`, from Applications, or from `~/Applications` if you built it from source
- `~/Library/Application Support/Readingale`, which holds the natural voice
- `~/Library/Application Support/ca.local.readingale`, which holds the random number for use counts
- `~/.local/share/uv` and `~/.cache/uv`, left by the voice's installer, unless you use [uv](https://github.com/astral-sh/uv) yourself

Then remove Readingale from the two lists in System Settings → Privacy & Security.

## Privacy

Readingale has no accounts or adverts. Released copies count how often they are opened, updated and start reading, under a
random number and with nothing about your books. Turn off **Share anonymous use counts** in the menu to stop it. [What it stores and when it goes online](https://aarishgilani.github.io/mac-reader/privacy.html).

## Licence

[GPL 3.0](LICENSE). You may use, change and share it; if you share a changed version, share its source under the same licence.
[Other people's work it uses](NOTICES.md).

## Release

Push a change to the app to `main`. GitHub Actions tests it, builds `Readingale.dmg` and publishes the next
patch release, such as `v1.5.1` after `v1.5.0`. The website in `docs/` always links to the latest release.

For a minor or major release, run **Build and release** from the Actions tab and choose which part to raise,
or set a higher version in `Info.plist`. Otherwise leave that version alone: the released number comes from the
git tags and is written into the app during the build.

### Signing

Releases are signed with a free, self-made certificate, so macOS can recognise an update as the same app and keep its
permissions. `make_certificate.sh` makes it once, on your own Mac, and stores it in the repo's GitHub secrets. Keep the
backup it leaves in `~/Documents/Readingale signing` private. It does not replace Apple's notarization.

Updates are also signed with a key of their own, made once by `make_update_key.sh` and backed up in the same folder.
Installed copies refuse an update without that signature. `Tests/test_update.sh` installs a real update to check all this.

## Code

- `Tests/panel`: draws the panel, the first-launch window and the menu bar birds to PNG files, to check how they look without reading a book.
- `Sources/Core`: page layout, sentences, page-change detection. No Apple frameworks.
- `Sources/App`: screen capture, speech, menu.
- `voice/voice_server.py`: the neural voice helper.
- `voice/spoken_text.py`: says "Mr." and other abbreviations properly. Test: `python3 Tests/test_spoken_text.py`
- Tests: `swiftc Sources/Core/*.swift Tests/main.swift -o /tmp/readingale-tests && /tmp/readingale-tests`
