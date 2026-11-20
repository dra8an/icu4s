"""Takes the cases of ICU4X's tests of its decimal number (utils/fixed_decimal) out of the Rust files, for
DecimalNumberTests (decision 109).

    python3 -I -B Verification/icu4x_decimal_cases.py <icu4x checkout> > Tests/Golden/icu4x-decimal.tsv

Each line: the number it starts from, the operations on it (separated by "|"), and the text that ICU4X's test expects.
An operation is its name and its arguments: "round_with_mode -1 HalfCeil", "pad_start 4". The tests are those whose
statements are all of the forms below: a number made from a string or an integer, operations on it, and assert_eq! of its
text. A statement of another form stops the case it is in; the script says how many it passed over. Those are the
cases at the limits of ICU4X's positions (i16::MIN, i16::MAX): a position of DecimalNumber is an Int, with no such limit.
"""
import re
import sys

root = sys.argv[1] + "/utils/fixed_decimal/src/"
TESTS = {
    "signed_decimal.rs": ["test_pad", "test_set_max_position", "test_rounding", "test_rounding_increment"],
    "decimal.rs": ["test_pad", "test_set_max_position", "test_rounding", "test_rounding_increment"],
}


def body(text, name):
    start = text.index("fn " + name + "()")
    i = text.index("{", start)
    depth = 0
    for j in range(i, len(text)):
        if text[j] == "{":
            depth += 1
        elif text[j] == "}":
            depth -= 1
            if depth == 0:
                return text[i + 1:j]
    raise AssertionError(name)


def mode(text):
    text = text.replace("SignedRoundingMode::Unsigned(UnsignedRoundingMode::", "").replace("UnsignedRoundingMode::", "")
    text = text.replace("SignedRoundingMode::", "").replace(")", "").strip()
    return text


NUMBER = re.compile(r"^let (?:mut )?dec = (?:Unsigned)?Decimal::(?:from_str\(\"([^\"]*)\"\)\.unwrap\(\)|from\((-?\d+)(?:u32|i32|u64|i64)?\))(?:\.multiplied_pow10\((-?\d+)\))?$")
OP = re.compile(r"^dec(?:\.absolute)?\.(\w+)\((.*)\)$", re.S)
ASSERT = re.compile(r"^assert_eq!\(\s*\"([^\"]*)\",\s*dec\.to_string\(\)\s*,?\s*\)$", re.S)
NAMES = {"ceil", "floor", "expand", "trunc", "round", "half_ceil", "half_floor", "half_expand", "half_trunc", "half_even",
         "round_with_mode", "round_with_mode_and_increment", "multiply_pow10", "pad_start", "pad_end", "set_max_position",
         "trim_start", "trim_end", "trim_end_if_integer"}

out, skipped = [], 0
for file, names in TESTS.items():
    text = open(root + file, encoding="utf-8").read()
    for name in names:
        source = re.sub(r"//[^\n]*", "", body(text, name))
        start, ops, alive = None, [], False
        for statement in source.split(";"):
            statement = " ".join(statement.split())
            if not statement or statement.startswith("pub(crate) use") or statement.startswith("use "):
                continue
            m = NUMBER.match(statement)
            if m:
                start, alive = m.group(1) if m.group(1) is not None else m.group(2), True
                ops = [f"multiply_pow10 {m.group(3)}"] if m.group(3) else []
                continue
            m = OP.match(statement)
            if m and m.group(1) in NAMES and alive:
                args = [a.strip() for a in re.split(r",(?![^(]*\))", m.group(2)) if a.strip()]
                args = [mode(a) if "Mode" in a else a.replace("RoundingIncrement::", "") for a in args]
                ops.append(" ".join([m.group(1)] + args))
                continue
            m = ASSERT.match(statement)
            if m and alive:
                out.append(f"{start}\t{'|'.join(ops)}\t{m.group(1)}")
                continue
            if alive:
                skipped += 1
            alive = False
        out.append("")

print("\n".join(line for line in out if line))
print(f"{len([l for l in out if l])} cases, {skipped} statements passed over", file=sys.stderr)
