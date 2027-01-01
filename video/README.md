# Onboarding video

Makes `docs/onboarding.mp4`, its captions (`.vtt`) and poster (`.webp`).

- `script.json`: the words, and the pause before each line. `say` is spoken and, unless there is a `show`, captioned. `|` splits a caption. `bird` lines are read by the bird.
- `sound.py`: speaks the script in Readingale's own voice (Kokoro, Heart) and writes the timeline everything else follows.
- `film.html`, `film.js`: the pictures, drawn for any moment by `render(seconds)`.
- `render.cjs`: takes the frames. `make.sh`: runs it all.

You need ffmpeg, Node with Playwright and its Chromium, the Inter font installed, and Python 3.12. From the top of the repo:

    python3.12 -m venv /tmp/film/venv
    /tmp/film/venv/bin/pip install -r voice/requirements.txt
    mkdir -p /tmp/film/model
    for f in kokoro-v1.0.onnx voices-v1.0.bin; do
      curl -L -o /tmp/film/model/$f https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/$f
    done
    PYTHON=/tmp/film/venv/bin/python bash video/make.sh /tmp/film/model /tmp/film/work

To look at a few moments without rendering everything, after `sound.py` has run: `node video/render.cjs /tmp/film/work 3.2 17`

If the welcome window in `Sources/App/Setup.swift` changes its wording, change it in `film.html` too.
