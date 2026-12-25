# Checks every <lang>.lproj file against en.lproj: same keys, same %@ / %d placeholders, same \n count, valid file.
# Usage: python3 Tools/check-localizations.py Chatbot-ios/Localization [InfoPlist.strings] [--show-untranslated]

import re, sys, subprocess, glob, os
root = sys.argv[1]
pat = re.compile(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)";\s*$')
def load(p):
    d = {}; bad = []
    for i, line in enumerate(open(p, encoding="utf-8"), 1):
        s = line.strip()
        if not s or s.startswith("/*") or s.startswith("*") or s.endswith("*/") or s.startswith("//"): continue
        m = pat.match(s)
        if not m: bad.append((i, s[:80])); continue
        if m.group(1) in d: bad.append((i, "duplicate " + m.group(1)))
        d[m.group(1)] = m.group(2)
    return d, bad
ph = re.compile(r'%(?:\d+\$)?[@dlfs]|%%')
def norm(v): return sorted(re.sub(r'\d+\$', '', x) for x in ph.findall(v))
name = sys.argv[2] if len(sys.argv) > 2 else "Localizable.strings"
en, _ = load(os.path.join(root, "en.lproj", name))
ok = True
for f in sorted(glob.glob(os.path.join(root, "*.lproj", name))):
    lang = f.split("/")[-2]
    if lang == "en.lproj": continue
    d, bad = load(f)
    lint = subprocess.run(["plutil", "-lint", f], capture_output=True, text=True).stdout.strip().split(": ")[-1]
    missing = [k for k in en if k not in d]; extra = [k for k in d if k not in en]
    phbad = [k for k in en if k in d and norm(en[k]) != norm(d[k])]
    nl = [k for k in en if k in d and en[k].count("\\n") != d[k].count("\\n")]
    same = [k for k in en if k in d and d[k] == en[k] and re.search(r'[a-z]{4,}', en[k])]
    status = "OK" if not (missing or extra or phbad or bad or nl) and lint == "OK" else "FIX"
    if status == "FIX": ok = False
    print(f"{lang:12} {len(d):4} keys  lint={lint}  missing={len(missing)} extra={len(extra)} placeholders={len(phbad)} newlines={len(nl)} bad={len(bad)} untranslated={len(same)}  {status}")
    for k in missing[:8]: print("   missing:", k)
    for k in extra[:8]: print("   extra:", k)
    for k in phbad[:8]: print("   placeholder:", k, "|", d[k])
    for k in nl[:5]: print("   newline:", k)
    for b in bad[:5]: print("   bad line:", b)
    if len(sys.argv) > 3: 
        for k in same: print("   same as English:", k, "|", d[k])
sys.exit(0 if ok else 1)
