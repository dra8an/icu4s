"""For each benchmark row: sample the row running alone (BENCH_LOOP) and count the share of samples whose stack is in the
standard library's text building (append, grow, joined, interpolation, +), and the icu4s function nearest above it."""
import subprocess, re, sys, os, time, collections
ROOT = os.path.expanduser("~/Projects/dra8an/icu4s")
BIN = ROOT + "/Tests/Benchmark/.build/release/Benchmark"
rows = [l.split("\t")[0] for l in open(ROOT + "/Verification/benchmarks/speed-icu4c.txt") if "\t" in l and not l.startswith("#")]
want = sys.argv[1:] or rows
TEXT = ("_StringGuts.append", "_StringGuts.grow", "_StringGuts.prepareForAppendInPlace", "String.append", "DefaultStringInterpolation",
        "joined(separator", "static String.+ ", "_SmallString.init(_:appending:)", "String.reserveCapacity", "_StringGuts.reserveCapacity",
        "_StringGuts._foreignGrow", "_StringGuts.uniqueNativeReserveCapacity", "specialized String.append", "String.+=")
def sample(row):
    env = dict(os.environ, BENCH_LOOP="4")
    p = subprocess.Popen([BIN, ROOT + "/Tests/Benchmark/Corpora", row], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.8)
    out = "/tmp/overnight-2026-12-11/t32/%s.sample" % row
    subprocess.run(["sample", str(p.pid), "2", "-file", out], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    p.kill(); p.wait()
    return out
def analyse(path):
    lines = open(path).read().split("\n")
    # leaf (top of stack) counts with their nearest Benchmark-binary caller
    stack = []; total = 0; text = 0; callers = collections.Counter()
    for l in lines:
        m = re.match(r"^([ +!:|]*)(\d+) (.*)$", l)
        if not m: continue
        depth = len(m.group(1)); n = int(m.group(2)); name = m.group(3)
        while stack and stack[-1][0] >= depth: stack.pop()
        stack.append((depth, name, n))
    return lines
def tree(path):
    # inclusive counts: a node is "text" if its name matches; count the samples of the outermost text frames
    lines = open(path).read().split("\n")
    nodes = []
    for l in lines:
        m = re.match(r"^([ +!:|]*)(\d+) (.*)$", l)
        if m: nodes.append((len(m.group(1)), int(m.group(2)), m.group(3)))
    if not nodes: return 0, 0, []
    # the main thread's root: the first node
    rootDepth = nodes[0][0]; total = sum(n for d, n, _ in nodes if d == rootDepth)
    text = 0; callers = collections.Counter(); inside = None; stack = []
    for d, n, name in nodes:
        while stack and stack[-1][0] >= d: stack.pop()
        if inside is not None and d <= inside: inside = None
        if inside is None and any(t in name for t in TEXT):
            text += n; inside = d
            for sd, sname in reversed(stack):
                if "(in Benchmark)" in sname and "measure" not in sname and "main" not in sname.split(" (in")[0]:
                    callers[re.sub(r"\s+\(in Benchmark\).*", "", sname)[:90]] += n; break
        stack.append((d, name))
    return total, text, callers.most_common(3)
for row in want:
    t, x, c = tree(sample(row))
    print("%-40s %5.1f%%  %s" % (row, 100.0 * x / max(t, 1), "; ".join("%s (%d)" % (k, v) for k, v in c)), flush=True)
