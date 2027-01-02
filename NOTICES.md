# Other people's work in Readingale

Readingale itself is under the [GNU General Public License, version 3](LICENSE).

## Inside the app

| Part | What it does | Licence |
| --- | --- | --- |
| [Sparkle 2.11.2](https://sparkle-project.org) | Installs updates | MIT, and others named in `Sparkle-LICENSE.txt` inside the app |
| [PostHog for Apple platforms 4.8.0](https://github.com/PostHog/posthog-ios) | Counts app opens, updates and reading starts | MIT, and others named in `PostHog-LICENSE.txt` inside the app |

## Downloaded to your Mac when you add the natural voice

These come from their own publishers and are not part of Readingale's download.

| Part | What it does | Licence |
| --- | --- | --- |
| [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) | The voices | Apache 2.0 |
| [kokoro-onnx](https://github.com/thewh1teagle/kokoro-onnx) | Runs the voices | MIT |
| [eSpeak NG](https://github.com/espeak-ng/espeak-ng) | Works out how words sound | GPL 3.0 or later |
| [espeakng-loader](https://github.com/thewh1teagle/espeakng-loader) | Loads eSpeak NG | MIT |
| [phonemizer](https://github.com/bootphon/phonemizer) | Talks to eSpeak NG | GPL 3.0 or later |
| [ONNX Runtime](https://onnxruntime.ai) | Runs the voice model | MIT |
| [NumPy](https://numpy.org) | Handles the sound | BSD 3-Clause, and others |
| [uv](https://github.com/astral-sh/uv) | Installs the parts above | MIT or Apache 2.0 |
| [Python](https://www.python.org) | Runs the voice helper | Python Software Foundation License |

Smaller Python packages that these need are listed in `voice/requirements.txt`, each under its own open-source licence.

## On the website

[Literata](https://github.com/googlefonts/literata), the typeface, is under the SIL Open Font License 1.1 (`docs/fonts/OFL.txt`).
The sample text is from *Pride and Prejudice* by Jane Austen, which is in the public domain.

Apple Books is a trademark of Apple Inc. Readingale is not affiliated with or endorsed by Apple.
