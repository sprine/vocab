#!/usr/bin/env python3
"""Distil WordNet into the word list the app bundles.

    Tools/build_wordlist.py <wordnet dict dir> > Shared/words.tsv

WordNet 3.0: https://wordnetcode.princeton.edu/3.0/WordNet-3.0.tar.gz (dict/)
Output columns: word, part of speech, definition, example, synonyms.
A word qualifies when its most common sense has a definition and an example
sentence that together fit the Lock Screen widget, and it is not an everyday one.
"""
import re
import sys
import textwrap
from collections import defaultdict
from pathlib import Path

POS = {"n": "noun", "v": "verb", "a": "adjective", "s": "adjective", "r": "adverb"}
FILES = {"noun": "n", "verb": "v", "adj": "a", "adv": "r"}
MAX_TAG_COUNT = 15
# The Lock Screen widget has three lines under the word, of about this many characters,
# and the small Home Screen widget gives the example two narrower ones.
LOCK_LINES, LOCK_DEFINITION_WIDTH, LOCK_EXAMPLE_WIDTH, SMALL_EXAMPLE_WIDTH = 3, 22, 26, 20
WORD = re.compile(r"[a-z]{5,13}")
UNSUITABLE = re.compile(
    r"offensive|vulgar|obscen|slang|derogat|ethnic|sexual|genital|excrement|"
    r"informal|archaic|British|Scottish|e\.g\.|\bgenus\b|\bfamily\b|\(", re.I)
# Found by reading the output: profanity, or an example too crude or grim for a Lock Screen
# and an App Store age rating. The definitions give the pattern above nothing to match.
EXCLUDED = set("""
    bestially bloody crucify engorgement frightful goddam goddamn goddamned goose gouge
    limply mainline perversely pinch seduce shitless undiluted
""".split())


def lines(text, width):
    return len(textwrap.wrap(text, width))


def fits(definition, example):
    return (lines(definition, LOCK_DEFINITION_WIDTH) + lines(example, LOCK_EXAMPLE_WIDTH) <= LOCK_LINES
            and lines(example, SMALL_EXAMPLE_WIDTH) <= 2)


def synsets(path):
    for line in path.read_text().splitlines():
        if line.startswith("  "):
            continue
        head, _, gloss = line.partition(" | ")
        fields = head.split()
        count = int(fields[3], 16)
        lemmas = [fields[4 + 2 * i] for i in range(count)]
        definition, *examples = [p.strip().strip('"') for p in gloss.split('; "')]
        yield fields[0], fields[2], lemmas, definition.strip("; "), examples


def tag_counts(path):
    """Occurrences of each lemma in WordNet's sense-tagged corpora, a rough frequency."""
    counts = defaultdict(int)
    for line in path.read_text().splitlines():
        key, _, _, count = line.split()
        counts[key.partition("%")[0]] += int(count)
    return counts


def first_senses(path):
    for line in path.read_text().splitlines():
        if line.startswith("  "):
            continue
        fields = line.split()
        pointers = int(fields[3])
        yield fields[0], fields[6 + pointers]


def main(directory):
    frequency = tag_counts(directory / "index.sense")
    best = {}
    for name, letter in FILES.items():
        table = {offset: rest for offset, *rest in synsets(directory / f"data.{name}")}
        for word, offset in first_senses(directory / f"index.{name}"):
            kind, lemmas, definition, examples = table[offset]
            if not WORD.fullmatch(word) or word in EXCLUDED or frequency[word] > MAX_TAG_COUNT:
                continue
            if len(definition) < 8 or UNSUITABLE.search(definition):
                continue
            stem = word[: max(4, len(word) - 2)]
            if word[:5] in definition.lower():  # circular: "numbing: causing numbness"
                continue
            example = next((e for e in examples if stem in e.lower()
                            and fits(definition, e) and len(e.split()) >= 4
                            and '"' not in e), None)
            if not example or UNSUITABLE.search(example):
                continue
            synonyms = [l.replace("_", " ") for l in lemmas
                        if l.lower() != word and "(" not in l][:3]
            example = example[0].upper() + example[1:]
            if example[-1] not in ".!?":
                example += "."
            row = (word, POS[kind], definition, example, ", ".join(synonyms))
            if word not in best or len(examples) > best[word][0]:
                best[word] = (len(examples), row)
    for word in sorted(best):
        print("\t".join(best[word][1]))


if __name__ == "__main__":
    main(Path(sys.argv[1]))
