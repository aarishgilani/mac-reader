# Page Reader

A menu bar app that reads Apple Books aloud in a natural voice and turns the pages itself.
Text recognition and speech both run on your Mac. No book text is sent anywhere.

## Install

Needs macOS 14 or later. The neural voice also needs Apple silicon.

Download it from [the website](https://aarishgilani.github.io/mac-reader/), or build it from source:

    bash install.sh

The first run asks for two permissions in System Settings → Privacy & Security:

- **Screen Recording**, to see the page. Quit and reopen Page Reader after allowing it.
- **Control of Books**, to turn the page.
  - macOS 27.3 or later: open **System & App Protection Override**, click **+**, add Page Reader,
    pick **Choose Apps** (not the whole-Mac option) and add Books.
  - Earlier versions: turn on Page Reader under **Accessibility**.

Running `install.sh` again rebuilds the app, and macOS then asks for both again.

## Use

Open a book in **page view, not scrolling view**, click the book icon in the menu bar and press
**Read Apple Books**. The Books window may be covered by other windows, but it must be on the current
desktop and not minimised. If Books ignores the key while in the background, Page Reader brings it forward.

**Read front window** reads whatever window is in front, once, without turning pages.

**Speed** sets how fast the voice talks. **Pause** sets the silence between sentences, from 0 to 1 second.
Both apply from the next sentence.

## Voices

The neural voices are Kokoro-82M, in English. For other languages, pick an Apple voice; the better ones are
downloaded in System Settings → Accessibility → Spoken Content → System Voice → Manage Voices
(choose "Premium" or "Enhanced"), then reopen Page Reader.

## Remove

Delete `~/Applications/Page Reader.app` and `~/Library/Application Support/PageReader`.

## Release

Raise the version in `Info.plist`, push, then publish a GitHub release tagged with it, such as `v1.1`.
GitHub Actions builds `PageReader.dmg` and attaches it. The website in `docs/` always links to the latest release.

## Code

- `Sources/Core`: page layout, sentences, page-change detection. No Apple frameworks.
- `Sources/App`: screen capture, speech, menu.
- `voice/voice_server.py`: the neural voice helper.
- `voice/spoken_text.py`: says "Mr." and other abbreviations properly. Test: `python3 Tests/test_spoken_text.py`
- Tests: `swiftc Sources/Core/PageText.swift Tests/main.swift -o /tmp/pagereader-tests && /tmp/pagereader-tests`
