"""Rewrites abbreviations the way they are said.

The neural voice pauses at every full stop, so "Mr. Malfoy" would come out as "Mister. Malfoy".
"""
import re

TITLES = {
    "Mr": "Mister", "Mrs": "Mrs", "Ms": "Ms", "Messrs": "Messers", "Dr": "Doctor", "Prof": "Professor",
    "Capt": "Captain", "Lt": "Lieutenant", "Sgt": "Sergeant", "Col": "Colonel", "Gen": "General",
    "Rev": "Reverend", "Hon": "Honourable", "Mt": "Mount",
}
BEFORE_NUMBER = {"No": "Number", "Fig": "Figure", "Vol": "Volume", "Ch": "Chapter", "p": "page", "pp": "pages"}
PHRASES = {"e.g.": "for example", "i.e.": "that is", "vs.": "versus", "cf.": "compare"}


def _words(table):
    return "|".join(sorted(map(re.escape, table), key=len, reverse=True))


RULES = [
    (re.compile(rf"\b({_words(TITLES)})\.(?=\s+[A-Z])"), lambda m: TITLES[m[1]]),
    # "in St. James" and "In St. James", but not "Baker St. He left"
    (re.compile(r"(\b[A-Z][a-z]{3,} )?\bSt\.(?=\s+[A-Z])"), lambda m: m[0] if m[1] else "Saint"),
    (re.compile(r"(?<=[a-z] )St\.(?=\s+[a-z]|,)"), "Street"),
    (re.compile(r"\b(Jr|Sr)\.(?=\s+[a-z]|,)"), lambda m: {"Jr": "Junior", "Sr": "Senior"}[m[1]]),
    (re.compile(rf"\b({_words(BEFORE_NUMBER)})\.(?=\s*\d)", re.I),
     lambda m: BEFORE_NUMBER.get(m[1]) or BEFORE_NUMBER.get(m[1].capitalize()) or BEFORE_NUMBER[m[1].lower()]),
    (re.compile(rf"(?<!\w)({_words(PHRASES)}),?(?=\s)", re.I), lambda m: PHRASES[m[1].lower()]),
    (re.compile(r"\betc\.(?=\s+[a-z]|[,;)])"), "et cetera"),
    (re.compile(r"\betc\."), "et cetera."),
    (re.compile(r"\bPh\.\s?D\.(?=\s+\S|,)"), "PhD"),
    # "J. K. Rowling" becomes "JK Rowling"; written together, letters are read one by one.
    (re.compile(r"\b(?:[A-Z]\.\s?){2,}(?=[A-Z][a-z])"), lambda m: re.sub(r"[.\s]", "", m[0]) + " "),
    # "U.S. army", "5 p.m. on": keep a stop only at the very end.
    (re.compile(r"\b(?:[A-Za-z]\.){2,}(?=\s+\w|['’,;:)])"), lambda m: m[0].replace(".", "").upper()),
    # "Harry S. Truman". "I." is usually the pronoun, and a bare "A" would be read as the article.
    (re.compile(r"\b([B-HJ-Z])\.(?=\s+[A-Z])"), r"\1"),
]


def spoken(text):
    for pattern, replacement in RULES:
        text = pattern.sub(replacement, text)
    return re.sub(r"\s+", " ", text).strip()
