"""Speaks for Page Reader. Runs offline, on this machine only.

Reads JSON lines on stdin:  {"id": 1, "text": "...", "voice": "af_heart", "speed": 1.0}
                            {"clear": true}   forget everything still waiting
Writes JSON lines on stdout: {"ready": true}, {"id": 1, "path": "/tmp/.../1.wav"} or {"id": 1, "error": "..."}
"""
import json
import os
import queue
import sys
import tempfile
import threading
import wave

import numpy as np
from kokoro_onnx import Kokoro
from spoken_text import spoken


def emit(message):
    sys.stdout.write(json.dumps(message) + "\n")
    sys.stdout.flush()


def main(folder):
    jobs = queue.Queue()

    def listen():
        for line in sys.stdin:
            message = json.loads(line)
            if message.get("clear"):
                while True:
                    try:
                        jobs.get_nowait()
                    except queue.Empty:
                        break
            else:
                jobs.put(message)
        jobs.put(None)  # the app has quit

    threading.Thread(target=listen, daemon=True).start()
    kokoro = Kokoro(os.path.join(folder, "kokoro-v1.0.onnx"), os.path.join(folder, "voices-v1.0.bin"))
    emit({"ready": True})

    with tempfile.TemporaryDirectory(prefix="pagereader-") as out:
        while (job := jobs.get()) is not None:
            try:
                voice = job["voice"]
                audio, rate = kokoro.create(spoken(job["text"]), voice=voice, speed=job["speed"],
                                            lang="en-gb" if voice[0] == "b" else "en-us")
                path = os.path.join(out, f"{job['id']}.wav")
                with wave.open(path, "wb") as f:
                    f.setnchannels(1)
                    f.setsampwidth(2)
                    f.setframerate(rate)
                    f.writeframes((np.clip(audio, -1, 1) * 32767).astype("<i2").tobytes())
                emit({"id": job["id"], "path": path})
            except Exception as error:  # one bad sentence must not end the session
                emit({"id": job["id"], "error": str(error)})


main(sys.argv[1])
