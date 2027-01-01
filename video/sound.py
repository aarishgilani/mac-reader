"""Speaks script.json in Readingale's own voice, the way the app does, and times the video to it.

Usage: sound.py <model folder> <work folder>
Writes narration.wav, timeline.json (when each line starts and how loud it is, for the beak) and onboarding.vtt.
"""
import json
import pathlib
import sys
import wave

import numpy as np
from kokoro_onnx import Kokoro

here = pathlib.Path(__file__).parent
sys.path.insert(0, str(here.parent / "voice"))
from spoken_text import spoken  # noqa: E402

FPS = 30
END = 2.3  # seconds on the last picture
RATE = 24000


def blocks(audio, size):
    """Loudness (RMS) of each block of `size` samples."""
    audio = np.pad(audio, (0, -len(audio) % size))
    return np.sqrt((audio.reshape(-1, size) ** 2).mean(axis=1))


def cuts(audio, parts):
    """Where each part of a line starts: the quietest moment near where its share of the letters ends."""
    quiet = np.convolve(blocks(audio, RATE // 100), np.ones(9) / 9, "same")
    total, letters, found = sum(map(len, parts)), 0, [0.0]
    for part in parts[:-1]:
        letters += len(part)
        guess = int(len(quiet) * letters / total)
        low = max(0, guess - 70)
        found.append((low + int(np.argmin(quiet[low:guess + 70]))) / 100)
    return found + [len(audio) / RATE]


def stamp(seconds):
    return f"{int(seconds // 60):02}:{seconds % 60:06.3f}"


def main(model, work):
    work.mkdir(parents=True, exist_ok=True)
    kokoro = Kokoro(str(model / "kokoro-v1.0.onnx"), str(model / "voices-v1.0.bin"))
    clock, clips, lines, captions = 0.0, [], {}, ["WEBVTT"]
    for line in json.loads((here / "script.json").read_text()):
        audio, rate = kokoro.create(spoken(line["say"].replace("|", "")), voice="af_heart", speed=1.0, lang="en-us")
        assert rate == RATE
        loud = np.flatnonzero(np.abs(audio) > 0.01)  # trim the silence at both ends
        audio = audio[max(0, loud[0] - rate // 50):loud[-1] + rate // 12].copy()
        fade = rate // 50
        audio[:fade] *= np.linspace(0, 1, fade)
        audio[-fade:] *= np.linspace(1, 0, fade)
        level = blocks(audio, rate // 20)
        audio *= 0.08 / np.sqrt((level[level > level.max() / 10] ** 2).mean())  # every line equally loud

        start = round((clock + line["gap"]) * FPS) / FPS
        clock = start + len(audio) / rate
        clips.append((start, audio))
        beak = blocks(audio, rate // FPS)
        lines[line["id"]] = {"start": start, "end": round(clock, 3),
                             "loud": [round(float(x), 2) for x in np.clip(beak / np.percentile(beak, 92), 0, 1)]}
        parts = line.get("show", line["say"]).split("|")
        times = cuts(audio, parts)
        for part, a, b in zip(parts, times, times[1:]):
            text = part.strip().replace("&", "&amp;")
            captions.append(f"{stamp(start + a)} --> {stamp(start + b)}\n" + (f"<v Readingale>{text}" if line.get("bird") else text))
        print(f"{line['id']:8}{start:7.2f} to {clock:6.2f}")

    length = round((clock + END) * FPS) / FPS
    track = np.zeros(round(length * RATE), dtype=np.float32)
    for start, audio in clips:
        at = round(start * RATE)
        track[at:at + len(audio)] += audio
    with wave.open(str(work / "narration.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((np.clip(track, -1, 1) * 32767).astype("<i2").tobytes())
    (work / "timeline.json").write_text(json.dumps({"fps": FPS, "length": length, "lines": lines}))
    (work / "onboarding.vtt").write_text("\n\n".join(captions) + "\n")
    print(f"length  {length:.2f} s")


main(*map(pathlib.Path, sys.argv[1:]))
