# Writes the values of "ok <end> <value>" in the number parsers' comparison as one decimal form (both sides): ICU4C's
# getDecimalNumber writes "1.2345E+3" and "-0.0" where icu4s writes "1234.5" and "-0".
import decimal, sys

decimal.getcontext().prec = 100
for line in sys.stdin:
    line = line.rstrip("\n")
    head, _, result = line.rpartition("\t")
    parts = result.split(" ")
    if parts[0] == "ok" and len(parts) in (3, 4) and parts[2] not in ("NaN", "Infinity", "-Infinity", "?"):
        number = decimal.Decimal(parts[2])
        if number.is_infinite():
            text = "-Infinity" if number.is_signed() else "Infinity"
        elif number.is_nan():
            text = "NaN"
        else:
            text = format(number.normalize(), "f")
        if number.is_finite() and number.is_zero():
            text = "-0" if number.is_signed() else "0"
        parts[2] = text
    print(head + "\t" + " ".join(parts))
