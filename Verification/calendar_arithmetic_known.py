"""The comparison of calendar arithmetic with ICU4C (overnight T27; PROGRESS D3): PlainDate's `added` and `until`
(Temporal's rules, decision 102) against Calendar::add and fieldDifference. Each difference is one of 3 kinds, by design
(Verification/known-differences.md, "Calendar arithmetic"); a difference of no kind is printed and counted as new.

  constrain  an add from a day 29 or later (or the last days of the 13th month of the Coptic and Ethiopic calendars)
             that ends 1 or 2 days apart: ICU4C constrains the day after each field it
             adds (1988-02-29 minus 1 year is 1987-02-28 before the months), Temporal once, after the years and months
             together.
  month-end  a difference (until) from a day 29 or later, or in or to the 13th month of the Coptic and Ethiopic
             calendars, whose months or days differ: ICU4C counts a month whose day is constrained onto the target
             (1952-03-29 to 1963-02-28: 10 years 11 months), Temporal does not (10 years 10 months 30 days); and a day
             apart where ICU4C constrained the years before the months.
  leap-month the Chinese and Korean calendars: ICU4C keeps a month's place in the year when it adds years (Korean
             1984-M10L-16 plus 5 years is 1989-M11-16), Temporal keeps its month code (1989-M10-16); a month apart, or
             a day where the months between are of other lengths. And the Hebrew calendar: across a year of 13
             months ICU4C counts 2 years where Temporal counts 1 year 12 months (5760-M05L-17 to 5758-M06-14: −2 years
             −3 days and −1 year −12 months −3 days); an add 28 days or more apart.

    calendar_arithmetic_known.py <icu4s output> <ICU4C output> <icu4s-verify> [--show n]
"""
import subprocess
import sys

LUNISOLAR = {"chinese", "dangi"}


def kind(ours, theirs, day):
    """The kind of a difference; `day`: (calendar, julian day) -> (month code, day of the month)."""
    fields = ours.split("\t")
    calendar = fields[1]
    if calendar in LUNISOLAR:
        return "leap-month"
    month, start = day(calendar, fields[2])
    if fields[0] == "A":
        apart = abs(int(fields[-1]) - int(theirs.split("\t")[-1]))
        if calendar == "hebrew" and apart >= 28:
            return "leap-month"
        return "constrain" if apart <= 2 and (start >= 29 or month == "M13") else None
    a = [int(x) for x in fields[-1].split()]
    b = [int(x) for x in theirs.split("\t")[-1].split()]
    if calendar == "hebrew" and a[2] == b[2] and abs((a[0] * 13 + a[1]) - (b[0] * 13 + b[1])) <= 1:
        return "leap-month"
    thirteenth = month == "M13" or day(calendar, fields[3])[0] == "M13"
    if a[0] == b[0] and abs(a[1] - b[1]) <= 1 and (start >= 29 or thirteenth):
        return "month-end"
    return None


def main():
    show = int(sys.argv[sys.argv.index("--show") + 1]) if "--show" in sys.argv else 10
    ours = open(sys.argv[1], encoding="utf-8").read().splitlines()
    theirs = open(sys.argv[2], encoding="utf-8").read().splitlines()
    if len(ours) != len(theirs):
        print("not the same number of lines: %d and %d" % (len(ours), len(theirs)))
    differing = [(a, b) for a, b in zip(ours, theirs) if a != b]
    same = len(ours) - len(differing)
    # The days whose fields the kinds read: the start, and for a difference its end.
    asked = sorted({(a.split("\t")[1], d) for a, _ in differing if a.split("\t")[1] not in LUNISOLAR
                    for d in a.split("\t")[2:(4 if a.startswith("U") else 3)]})
    told = subprocess.run([sys.argv[3], "calendar-arithmetic"], input="".join("F\t%s\t%s\n" % q for q in asked),
                          capture_output=True, text=True).stdout.splitlines()
    fields = {}
    for line in told:
        parts = line.split("\t")
        year, month, day = parts[3].rsplit("-", 2)
        fields[(parts[1], parts[2])] = (month, int(day))
    counts, new = {}, []
    for a, b in differing:
        found = kind(a, b, lambda calendar, d: fields[(calendar, d)])
        if found is None:
            new.append((a, b))
            continue
        key = (a.split("\t")[1], a.split("\t")[0], found)
        counts[key] = counts.get(key, 0) + 1
    for (calendar, operation, found), n in sorted(counts.items()):
        print("  %-20s %s %-10s %d" % (calendar, "add  " if operation == "A" else "until", found, n))
    total = {}
    for (_, _, found), n in counts.items():
        total[found] = total.get(found, 0) + n
    print("compared: %d cases. The same: %d. Different by design: %d (%s). New: %d" % (
        len(ours), same, sum(total.values()), ", ".join("%s %d" % item for item in sorted(total.items())), len(new)))
    for a, b in new[:show]:
        print("  new: %s | ICU4C %s" % (a, b.split("\t")[-1]))


if __name__ == "__main__":
    main()
