import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "voice"))
from spoken_text import spoken

CASES = {
    "“I don’t think so, Mr. Malfoy,” said Harry.": "“I don’t think so, Mister Malfoy,” said Harry.",
    "He met Mrs. Weasley and Dr. Grant in St. James Park.": "He met Mrs Weasley and Doctor Grant in Saint James Park.",
    "In St. Petersburg.": "In Saint Petersburg.",
    "On Baker St. He left.": "On Baker St. He left.",
    "J. K. Rowling and Harry S. Truman met.": "JK Rowling and Harry S Truman met.",
    "At 5 p.m. on Monday the U.S. Army left at 6 p.m.": "At 5 PM on Monday the US Army left at 6 p.m.",
    "Prof. Snape vs. Capt. Hook, e.g. in Fig. 3, etc. and so on.":
        "Professor Snape versus Captain Hook, for example in Figure 3, et cetera and so on.",
    "A. A. Milne, Ph.D., woke at 5 a.m. to write.": "AA Milne, PhD, woke at 5 AM to write.",
    "Bring pens, etc.": "Bring pens, et cetera.",
    "No. He is as tall as I. No. 5 is.": "No. He is as tall as I. Number 5 is.",
    "It cost 3.5 dollars... or so. The end.": "It cost 3.5 dollars... or so. The end.",
    "She took a nap. 3 hours passed.": "She took a nap. 3 hours passed.",
}
failed = [(text, spoken(text), want) for text, want in CASES.items() if spoken(text) != want]
for text, got, want in failed:
    print(f"FAIL {text}\n  got  {got}\n  want {want}")
print(f"{len(CASES) - len(failed)} of {len(CASES)} passed")
sys.exit(bool(failed))
