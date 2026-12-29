import collections
import difflib
import itertools
import json
import pathlib
import re

categories = "Self-love|Confidence|Motivation|Anxiety and overthinking|Personal growth|Discipline|Happiness|Gratitude|Relationships|Academic motivation|Fitness|Difficult days|Morning encouragement|Evening reflection".split("|")
rows = json.loads((pathlib.Path(__file__).resolve().parents[1] / "YoursTruly/Quotes-v1.json").read_text())
counts = collections.Counter()
ids = set()
texts = {}
for row in rows:
    key = row["id"]
    primary = row["primaryCategory"]
    line = row["text"]
    normalized = " ".join(re.findall(r"\w+", line.casefold()))
    if not key.strip() or key in ids or not normalized or normalized in texts:
        raise ValueError(key)
    if primary not in row["categories"] or not set(row["categories"]) <= set(categories):
        raise ValueError(key)
    if row["tone"] not in ("Gentle", "Energizing") or not set(row["timeOfDay"]) <= {"morning","afternoon","evening"}:
        raise ValueError(key)
    if len(line) > 110:
        print("Review widget fit", key)
    counts[primary] += 1
    ids.add(key)
    texts[normalized] = key
for a,b in itertools.combinations(texts,2):
    if len(set(a.split()) & set(b.split())) >= 3 and difflib.SequenceMatcher(None,a,b).ratio() >= .78:
        print("Review similarity", texts[a], texts[b])
for name in categories:
    print(name, counts[name])
    if counts[name] < 3:
        raise ValueError(name)
print("Total", len(rows))
