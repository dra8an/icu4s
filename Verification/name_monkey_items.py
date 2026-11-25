# Random locale identifiers for the comparison of display names with ICU4C: a language (known, deprecated, unknown),
# at times a script, a region (letters or digits, known or not), variants, and keywords of -u-, -t- and -x-, each as
# an item for LocaleDisplayNames ("locale"; ICU4C's older functions are not in the library, D52). One item on each line.
# Seeded.
# Usage: python3 -I -B Verification/name_monkey_items.py <count> > Verification/name-monkey-items.txt
import os
import random, sys

LANGUAGES = ["en", "de", "fr", "zh", "ja", "sr", "pt", "es", "ar", "hi", "yue", "nds", "gsw", "iw", "in", "sh", "mo", "tl", "no", "nb",
             "xx", "qaa", "und", "zxx", "mul", "art", "sgn", "tlh", "haw", "ksh", "ckb", "fa", "ku", "az", "uz", "pa", "ms", "jbo", "eo"]
SCRIPTS = ["Latn", "Cyrl", "Arab", "Hans", "Hant", "Jpan", "Kore", "Deva", "Zzzz", "Zyyy", "Zinh", "Qaaa", "Abcd", "Brai", "Adlm"]
REGIONS = ["US", "GB", "DE", "CN", "TW", "HK", "BR", "PT", "MX", "419", "001", "150", "142", "ZZ", "QO", "XK", "EU", "UN", "AQ", "999",
           "830", "CS", "SU", "YU", "BU", "DD"]
VARIANTS = ["POSIX", "VALENCIA", "1901", "1996", "POLYTON", "FONIPA", "PINYIN", "SCOUSE", "SAAHO", "BOONT", "ABCDEFGH", "1234"]
KEYWORDS = ["-u-ca-japanese", "-u-ca-islamic-umalqura", "-u-co-phonebk", "-u-co-pinyin", "-u-cu-eur", "-u-cu-xyz", "-u-nu-arab",
            "-u-nu-hanidec", "-u-hc-h23", "-u-hc-h11", "-u-ms-metric", "-u-rg-gbzzzz", "-u-sd-gbsct", "-u-fw-mon", "-u-lb-strict",
            "-u-ka-noignore", "-u-kn", "-u-kf-upper", "-u-va-posix", "-u-em-emoji", "-u-dx-thai", "-t-und-latn", "-t-ja-m0-ungegn",
            "-x-private", "-u-ca-gregory-co-standard"]

def main():
    count = int(sys.argv[1])
    # Another seed for a run with other random inputs: the environment variable MONKEY_SEED (the committed lists use
    # the default).
    rng = random.Random(int(os.environ.get("MONKEY_SEED", "20261125")))
    seen = set()
    while len(seen) < count:
        parts = [rng.choice(LANGUAGES)]
        if rng.random() < 0.35: parts.append(rng.choice(SCRIPTS))
        if rng.random() < 0.6: parts.append(rng.choice(REGIONS))
        if rng.random() < 0.2: parts.append(rng.choice(VARIANTS).lower())
        identifier = "-".join(parts)
        if rng.random() < 0.4:
            # Extensions in canonical order: -t- before -u- before -x- (the order of their letters).
            chosen = sorted(set(rng.sample(KEYWORDS, rng.randint(1, 2))), key=lambda k: (k[1], k))
            # One value for each key of -u- (a key twice is not a valid identifier).
            keys = [k.split("-")[2] for k in chosen if k.startswith("-u-")]
            if len(keys) != len(set(keys)) or (len(keys) > 1 and any(len(k.split("-")) > 4 for k in chosen if k.startswith("-u-"))):
                chosen = chosen[:1]
            if sum(1 for k in chosen if k.startswith("-u-")) > 1:
                u = [k[3:] for k in chosen if k.startswith("-u-")]
                chosen = [k for k in chosen if not k.startswith("-u-")] + ["-u-" + "-".join(u)]
                chosen.sort(key=lambda k: (k[1], k))
            identifier += "".join(chosen)
        if identifier not in seen:
            seen.add(identifier)
            print("locale " + identifier)

main()
