#!/usr/bin/env python3
"""Static guards for AGENTS.md rules that a pattern can state, in well under a second.

    tools/rulecheck.py [--list] [PATH...]

Each rule reads code with comments removed and names the line that breaks it. A rule's
`bad` and `good` samples run first, so a pattern that stopped matching fails the check
instead of passing everything. Runtime checks judge whether the physics is right; this
only catches the shape of a known mistake early (a second G, a threshold outside
structure.gd, a kernel constant changed on one side).
"""
import argparse
import ast
import fnmatch
import math
from pathlib import Path
import re
import subprocess
import sys
from typing import NamedTuple

ROOT = Path(__file__).resolve().parent.parent
CODE = ("sim/*", "ui/*", "core/*", "render/*", "main.gd", "native/*")


class Rule(NamedTuple):
    name: str
    why: str
    files: tuple
    pattern: str
    bad: tuple
    good: tuple
    exclude: tuple = ()


RULES = (
    Rule("one-G", "G = 4π² is defined once, in sim/physics.gd; other unit systems derive from Physics.G",
         ("sim/*.gd", "core/*.gd", "ui/*.gd", "render/*.gd", "main.gd"), r"^\s*const\s+G\s*(?::\s*\w+\s*)?:?=(?!.*\bPhysics\.G\b)",
         ("const G := 39.478", "const G: float = 4.0 * PI * PI"), ("const G := Physics.G * MASS_UNIT_SUN", "\tvar G := _pattern_table(k)"),
         exclude=("sim/physics.gd",)),
    Rule("one-GM-sun", "GM☉ is Rocketry.GM_SUN; a second copy drifts from the one the orrery year is built on",
         CODE, r"\b1\.327\d*e\+?20\b", ("var mu := 1.32712440018e20", "const GMS = 1.327e20;"), ("var mu := Rocketry.GM_SUN",),
         exclude=("sim/flight/rocketry.gd",)),
    Rule("thresholds-in-structure", "structural limits (Chandrasekhar, TOV) live in structure.gd's LIMITS, never in a second place",
         CODE, r"(?i)\b(?:chandra\w*|tov\w*)\b[^\n]{0,40}?(?<![\w.])(?:1\.[3-5]\d*|2\.[0-4]\d*)(?![\w.])",
         ('var chandra_mass := 1.44', 'var chandrasekhar := 1.44', 'const TOV_MAX := 2.17'),
         ('if mass > Structure.LIMITS.chandrasekhar:', 'var tov := Structure.tov_limit(spin)'),
         exclude=("sim/structure.gd",)),
    Rule("rs-from-mass", "a black hole's rs comes from its mass (Physics.schwarzschild); a spec cannot override it",
         CODE, r"\bspec\s*(?:\.rs\b|\[\s*\"rs\"\s*\]|\.get\(\s*\"rs\")", ('b.rs = spec.get("rs", 0.0)', 'var r: float = spec["rs"]'),
         ('b.rs = Physics.schwarzschild(b.mass)', 'out["rs"] = b.rs')),
    Rule("scale-free-physics", "scene/body scale and true-scale toggles must not change physics; they belong to rendering",
         ("sim/physics.gd", "sim/nbody.gd", "sim/structure.gd", "sim/stellar.gd", "sim/climate*.gd", "sim/atmosphere.gd", "sim/ebm.gd",
          "core/body.gd", "native/nbody.c"),
         r"\b(?:scene_scale|sceneScale|bodyScale|body_scale|true_scale|trueScale|render_radius|hole_render_radius)\b",
         ("var soft := b.radius * state.scene_scale", "if true_scale: r = b.radius"), ("var soft := b.contact_au",)),
    Rule("physics-double", "physics state is double: DVec3, never Vector3",
         ("sim/physics.gd", "sim/nbody.gd", "core/body.gd", "sim/flight/orbit.gd", "sim/flight/rocketry.gd", "sim/flight/vessel.gd"),
         r"\bVector3\b", ("var pos := Vector3()", "func at(p: Vector3) -> void:"), ("var pos := DVec3.new()",)),
    Rule("flight-si", "sim/flight is SI; AU-unit Physics constants enter only through Rocketry's conversions",
         ("sim/flight/*.gd",), r"\bPhysics\.(?:G|C|AU_PER_KM|AU_PER_RSUN|schwarzschild|circular_speed|vis_viva)\b",
         ("var mu := Physics.G * m", "var c := Physics.C"), ("var mu := Rocketry.GM_SUN * mass_sun", "var a := Physics.Gradient")),
    Rule("visuals-read-only", "a body visual must not change physical mass, position or velocity",
         ("sim/*_visual.gd", "sim/marker.gd", "sim/trail.gd", "sim/painter.gd", "render/*.gd"),
         r"\b\w+\.(?:mass|pos|vel|acc)\s*(?:[-+*/]?=)(?!=)|\.(?:pos|vel|acc)\.(?:set_v|copy_from|add_scaled_in|scale_in|add_in|sub_in)\(",
         ("b.mass = 2.0", "body.vel.copy_from(v)", "b.pos.add_scaled_in(d, 1.0)"), ("var m := b.mass", "if b.mass == 0.0:", "node.position = p")),
    Rule("surface-reads-only", "sim/surface reads the world and writes nothing back: not to Climate, not to any body "
         "(spin_phase, the visual's display turn, excepted)",
         ("sim/surface/*.gd",), r"\b(?:climate|Climate)\.\w+\s*(?:[-+*/]?=)(?!=)|\b(?:b|body|world)\.(?!spin_phase\b)\w+\s*(?:[-+*/]?=)(?!=)",
         ("b.climate.temp = t", "body.mass -= 1.0", "Climate.HOME_INPUTS = x"),
         ("var t: float = b.climate.temp", "self.temp = world_temp", "body.spin_phase = best_phase")),
    Rule("lessons-data-only", "sim/lessons.gd is data with no scene access; lessonui.gd executes its requests",
         ("sim/lessons.gd",), r"\b(?:get_tree|get_node|get_parent|Engine\.get_main_loop|add_child)\s*\(|(?<![\w\"'])\$[A-Za-z_\"]",
         ("get_tree().paused = true", "var hud = $HUD"), ('"do": {"focus": "earth"}', 'var cost := "$5"')),
    Rule("campus-loads-late", "a preload loads with the script, in every mode; the campus's files come through Finishes.files()",
         ("sim/expedition/*.gd",), r"preload\(\s*\"[^\"]*\.(?:webp|png|glb|tres|res|tscn)\"",
         ('const SHEET := preload("res://assets/campus/surface/hall_signs.webp")',), ('const Garden := preload("res://sim/expedition/garden.gd")', 'load(DIR+id+"_a.webp")')),
    Rule("workers-share", "workers that enter new GDScript together can crash the engine; U.share and GwJobs let the first go alone",
         ("sim/*.gd", "core/*.gd", "ui/*.gd", "render/*.gd", "tools/*.gd", "main.gd"), r"\badd_group_task\s*\(",
         ("var id := WorkerThreadPool.add_group_task(f, n, -1, true)",), ('U.share(n, f, "rows")', "WorkerThreadPool.add_task(f)"),
         exclude=("core/u.gd", "sim/events/gw/gw_jobs.gd")),
    Rule("no-native-fma", "native kernels must match GDScript bit for bit; explicit FMA breaks IEEE rounding parity",
         ("native/*",), r"\b(?:vfmaq?_\w+|vfmsq?_\w+|fma[fl]?|__builtin_fma\w*)\s*\(",
         ("acc = vfmaq_f64(acc, a, b);", "double x = fma(a, b, c);", "double y = __builtin_fma(a, b, c);"),
         ("acc = vaddq_f64(acc, vmulq_f64(a, b));",)),
    Rule("native-fp-flags", "native/build.sh must never enable fast-math or FP contraction",
         ("native/build.sh",), r"-ffast-math|-Ofast\b|-ffp-contract=(?:on|fast)\b|-f(?:unsafe-math-optimizations|associative-math|reciprocal-math|finite-math-only)\b",
         ("cc -O3 -ffast-math foo.c", "cc -O3 -ffp-contract=fast foo.c", "cc -Ofast foo.c", "cc -O3 -fassociative-math foo.c"),
         ("cc -O3 -ffp-contract=off -fno-fast-math foo.c",)),
    Rule("no-shader-isnan", "Metal fast-math can fold isnan/isinf away; guard denominators and check bounds directly",
         ("shaders/*",), r"\b(?:isnan|isinf)\s*\(",
         ("if (isnan(x)) x = 0.0;", "if (isinf(v.x)) return;"), ("if (!(x >= 0.0)) x = 0.0;",)),
)

# Flags native/build.sh must always pass to keep C kernels bit-identical with GDScript.
REQUIRED_NATIVE_FLAGS = ("-ffp-contract=off", "-fno-fast-math", "-fno-builtin-sin", "-fno-builtin-cos")

# Constants shared across paired files: they must agree exactly.
TWINS = (("sim/physics.gd", "native/nbody.c", {"G": "G", "C": "C_LIGHT", "PN_LIMIT": "PN_LIMIT", "YOSHIDA_W1": "YOSHIDA_W1",
                                                "YOSHIDA_W0": "YOSHIDA_W0", "TIDE_REACH": "TIDE_REACH"}),
         ("sim/nbody.gd", "native/nbody.c", {"STRIDE": "STRIDE"}),
         ("main.gd", "native/nbody.c", {"STEP_GUARD": "STEP_GUARD"}),
         ("sim/galaxy/gal_live.gd", "native/galaxy_live.c", {"STRIDE": "LV_STRIDE", "LEAF": "LV_LEAF",
                                                              "DEPTH": "LV_DEPTH", "GROUP": "LV_GROUP"}),
         ("sim/galaxy/gal_encounter.gd", "native/galaxy_encounter.c", {"G_STRIDE": "EN_STRIDE"}),
         ("render/lens_pass.gd", "shaders/lens/lens_common.gdshaderinc",
          {"MAX_HOLES": "MAX_HOLES", "SCHWARZSCHILD_ISCO": "R_FLARE"}),
         ("sim/surface/surface_shadow.gd", "shaders/surface/surface_shadow.gdshaderinc",
          {"STEPS": "SURF_SHADOW_STEPS", "FIRST": "SURF_SHADOW_FIRST", "GROWTH": "SURF_SHADOW_GROWTH",
           "BIAS": "SURF_SHADOW_BIAS", "BIAS_K": "SURF_SHADOW_BIAS_K"}),
         ("shaders/sky/sky.gdshaderinc", "shaders/sky/sky_accel_build.glsl",
          {"SKY_THICK_STRENGTH": "SKY_THICK_STRENGTH", "SKY_GRID_BOUND2": "SKY_GRID_BOUND2",
           "SKY_MASK_R": "SKY_MASK_R", "SKY_MASK_R_COARSE": "SKY_MASK_R_COARSE"}),
         ("sim/surface/floater.gd", "native/floater_hydro.c",
          {"PROBES": "FL_PROBES", "PROBE_STEP": "FL_PROBE_STEP", "SNAP": "FL_SNAP",
           "CD_PUSH": "FL_CD_PUSH", "CD_PULL": "FL_CD_PULL", "CD_AIR": "FL_CD_AIR"}),
         ("sim/galaxy/gal_visual.gd", "native/gal_bake.c",
          {"BAR_ANNULUS": "GB_BAR_ANNULUS"}))


def strip_comments(text, suffix):
    """Comments blanked, strings and line numbers kept."""
    out, i, n = [], 0, len(text)
    hash_comments = suffix in (".gd", ".py", ".sh")
    while i < n:
        c = text[i]
        if c in "\"'":
            quote = text[i:i + 3] if text[i:i + 3] in ('"""', "'''") else c
            j = i + len(quote)
            while j < n and not text.startswith(quote, j):
                j += 2 if text[j] == "\\" else 1
            out.append(text[i:j + len(quote)])
            i = j + len(quote)
        elif (hash_comments and c == "#") or (not hash_comments and text.startswith("//", i)):
            while i < n and text[i] != "\n":
                i += 1
        elif not hash_comments and text.startswith("/*", i):
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
            out.append("\n" * text.count("\n", i, j))
            i = j
        else:
            out.append(c)
            i += 1
    return "".join(out)


LISTED = []


def tracked(patterns, exclude=()):
    if not LISTED:
        LISTED.extend(subprocess.run(["git", "ls-files", "--cached", "--others", "--exclude-standard"], cwd=ROOT,
                                     capture_output=True, text=True, check=True, timeout=60).stdout.splitlines())
    listed = LISTED
    return sorted(p for p in listed if any(fnmatch.fnmatch(p, g) for g in patterns) and not any(fnmatch.fnmatch(p, g) for g in exclude)
                  and p.endswith((".gd", ".c", ".h", ".gdshader", ".gdshaderinc", ".glsl", ".sh")) and (ROOT / p).is_file())


def constants(path):
    """{name: value} of a file's numeric constants, evaluated (PI, TAU and the file's own
    earlier constants, plus Rocketry's for physics.gd)."""
    text = strip_comments((ROOT / path).read_text(encoding="utf-8"), Path(path).suffix)
    env = {"PI": math.pi, "TAU": math.tau}
    if path.endswith(".gd"):
        rocketry = strip_comments((ROOT / "sim/flight/rocketry.gd").read_text(encoding="utf-8"), ".gd")
        found = re.findall(r"^const\s+(\w+)\s*:?=\s*([^\n]+)$", rocketry, re.M)
        env.update({f"Rocketry.{k}": v for k, v in evaluate(found, {"PI": math.pi, "TAU": math.tau}).items()})
        pairs = re.findall(r"^const\s+(\w+)\s*(?::\s*\w+\s*)?:?=\s*([^\n]+)$", text, re.M)
    elif path.endswith((".gdshader", ".gdshaderinc", ".glsl")):
        pairs = re.findall(r"^(?:#define\s+(\w+)\s+([^\n]+)|const\s+(?:float|int)\s+(\w+)\s*=\s*([^;]+);)", text, re.M)
        pairs = [(a or c, b or d) for a, b, c, d in pairs]
    else:
        pairs = re.findall(r"^static\s+const\s+double\s+(\w+)\s*=\s*([^;]+);", text, re.M)
        pairs += re.findall(r"^#define\s+(\w+)\s+([-+0-9.eE]+)\s*$", text, re.M)
    return evaluate(pairs, env)


def evaluate(pairs, env):
    values = {}
    for name, expression in pairs:
        expression = expression.strip()
        for key in sorted(env, key=len, reverse=True):
            expression = re.sub(rf"(?<![\w.]){re.escape(key)}(?![\w])", repr(env[key]), expression)
        try:
            tree = ast.parse(expression, mode="eval")
            if all(isinstance(node, (ast.Expression, ast.BinOp, ast.UnaryOp, ast.Constant, ast.operator, ast.unaryop)) for node in ast.walk(tree)):
                values[name] = env[name] = float(eval(compile(tree, "<const>", "eval"), {"__builtins__": {}}))
        except (SyntaxError, ValueError, TypeError, ZeroDivisionError):
            continue
    return values


PACKED_ALIAS_DECL = re.compile(r"^(\s*)var\s+(\w+)\s*(?::\s*Packed\w+Array\s*=?|:=)\s*([^\n]+)$")
PACKED_VAR_DECL = re.compile(r"^\s*var\s+(\w+)\s*(?::\s*Packed\w+Array\b|:=\s*Packed\w+Array\s*\()")
PACKED_PARAM_RX = re.compile(r"\b(\w+)\s*:\s*Packed\w+Array\b")
PACKED_ALIAS_HINT = re.compile(r"\bPacked\w+Array\b")
FUNC_HDR_RX = re.compile(r"^\s*(?:static\s+)?func\b")
PACKED_MUT_METHODS = (
    "append|append_array|push_back|resize|fill|set|insert|remove_at|clear|reverse|sort"
    "|encode_u8|encode_s8|encode_u16|encode_s16|encode_u32|encode_s32|encode_u64|encode_s64"
    "|encode_half|encode_float|encode_double"
)


def _indent_len(line):
    return len(line) - len(line.lstrip(" \t"))


def check_packed_alias_mutations(code):
    """Find GDScript variables conditionally aliased to an existing Packed*Array (`a if c else b`)
    that are subsequently mutated in place — under Packed*Array's copy-on-write contract, writes
    to a conditional alias risk detaching from the source arrays."""
    hits = []
    lines = code.splitlines()
    known_packed = set()
    for i, line in enumerate(lines):
        if FUNC_HDR_RX.match(line):
            known_packed = set(PACKED_PARAM_RX.findall(line))
            continue
        pm = PACKED_VAR_DECL.match(line)
        if pm:
            known_packed.add(pm.group(1))
        m = PACKED_ALIAS_DECL.match(line)
        if not m:
            continue
        indent, name, rhs = m.group(1), m.group(2), m.group(3).strip()
        if re.match(r"^Packed\w+Array\s*\(", rhs):
            continue
        if not (re.search(r"\bif\b", rhs) and re.search(r"\belse\b", rhs)):
            continue
        rhs_ids = set(re.findall(r"(?<!\.)\b([A-Za-z_]\w*)\b", rhs))
        if not (PACKED_ALIAS_HINT.search(line) or (rhs_ids & known_packed)):
            continue
        known_packed.add(name)
        decl_indent = len(indent)
        redecl_rx = re.compile(rf"^\s*(?:var\s+)?{re.escape(name)}\s*(?::?=)\s*")
        mut_rx = re.compile(
            rf"(?<!\.)\b{re.escape(name)}\s*(?:\.(?:{PACKED_MUT_METHODS})\s*\("
            r"|\[[^;\n\]]*(?:\[[^;\n\]]*\][^;\n\]]*)*\]\s*(?:[-+*/]?=)(?!=))"
        )
        for j in range(i + 1, len(lines)):
            nxt = lines[j]
            if not nxt.strip():
                continue
            if FUNC_HDR_RX.match(nxt) or _indent_len(nxt) < decl_indent or redecl_rx.match(nxt):
                break
            if mut_rx.search(nxt):
                hits.append((i + 1, j + 1, line.strip()[:120], nxt.strip()[:120]))
                break
    return hits


# Shaders of the world the temperature camera draws a second time.
TEMP_PASS_SHADERS = ("shaders/bodies/*.gdshader", "shaders/events/*.gdshader", "shaders/galaxy/*.gdshader", "shaders/sky/*.gdshader")


def misses_temp_pass(code, read=lambda path: ""):
    """Whether a spatial shader, or what it includes, never asks which pass it is drawn in."""
    if not re.search(r"\bshader_type\s+spatial\b", code) or re.search(r"\bis_temp_pass\s*\(", code):
        return False
    included = re.findall(r'#include\s+"res://([^"]+)"', code)
    return not any(re.search(r"(?<!bool )\bis_temp_pass\s*\(", read(path)) for path in included)


def selftest():
    problems = []
    include = '#include "res://a.gdshaderinc"\n'
    for code, inc, want in (("shader_type spatial;\nvoid fragment() { ALBEDO = c; }", "", True),
                            ("shader_type spatial;\n" + include, "bool is_temp_pass(uint layers) { return true; }", True),
                            ("shader_type spatial;\nvoid fragment() { if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard; }", "", False),
                            ("shader_type spatial;\n" + include, "void f() { if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard; }", False),
                            ("shader_type canvas_item;", "", False)):
        if misses_temp_pass(code, lambda path: inc) != want:
            problems.append(f"temperature-pass: sample misjudged: {code!r}")
    for rule in RULES:
        regex = re.compile(rule.pattern)
        problems += [f"{rule.name}: bad sample not matched: {s!r}" for s in rule.bad if not regex.search(s)]
        problems += [f"{rule.name}: good sample matched: {s!r}" for s in rule.good if regex.search(s)]
    bad_cows = (
        "func f():\n\tvar dst: PackedFloat32Array = a if c else b\n\tdst.append(1.0)\n",
        "func f():\n\tvar a := PackedFloat32Array()\n\tvar b := PackedFloat32Array()\n\tvar dst := a if c else b\n\tdst.append(1.0)\n",
        "func f(a: PackedByteArray, b: PackedByteArray):\n\tvar dst := a if c else b\n\tdst.encode_float(0, 1.0)\n",
        "func f(a: PackedFloat32Array, b: PackedFloat32Array):\n\tvar dst := a if c else b\n\tdst[idx[0]] = 2.0\n",
    )
    good_cows = (
        "func f():\n\tvar ch: PackedFloat32Array = a if c else b\n\treturn ch[0]\n",
        "func f(a: PackedFloat32Array, b: PackedFloat32Array):\n\tvar dst := a if c else b\n\trev[i] = dst[i]; rev[i + 1] = dst[i + 1]\n",
        "func f(a: PackedFloat32Array, b: PackedFloat32Array):\n\tif c:\n\t\tvar dst := a if d else b\n\t\treturn dst[0]\n\tvar dst := PackedFloat32Array()\n\tdst.append(1.0)\n",
        "func f(a: PackedFloat32Array, b: PackedFloat32Array):\n\tvar dst := a if c else b\n\tother.dst.append(1.0)\n",
        "func f(a: PackedByteArray, b: PackedByteArray):\n\tvar dst := a if c else b\n\tdst = dst.duplicate()\n\tdst.resize(16)\n",
    )
    for sample in bad_cows:
        if not check_packed_alias_mutations(sample):
            problems.append(f"packed-array-alias-mutation: bad sample not matched: {sample!r}")
    for sample in good_cows:
        if check_packed_alias_mutations(sample):
            problems.append(f"packed-array-alias-mutation: good sample matched: {sample!r}")
    if not all(flag in "cc -O3 -ffp-contract=off -fno-fast-math -fno-builtin-sin -fno-builtin-cos" for flag in REQUIRED_NATIVE_FLAGS):
        problems.append("native-required-flags: selftest baseline flags mismatch")
    return problems


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("paths", nargs="*", help="only these repository paths (default: every file a rule covers)")
    parser.add_argument("--list", action="store_true", help="print the rules and why each exists")
    options = parser.parse_args()
    if options.list:
        for rule in RULES:
            print(f"{rule.name}: {rule.why}")
        print("packed-array-alias-mutation: mutating a conditionally aliased Packed*Array detaches a copy-on-write clone")
        print("native-required-flags: native/build.sh keeps exact IEEE FP flags (-ffp-contract=off, -fno-fast-math, -fno-builtin-sin/cos)")
        print("temperature-pass: every spatial shader in the orrery's world publishes its temperature or discards (docs/godot.md)")
        print("kernel-twins: constants shared across paired kernels or shaders have one value")
        return 0
    failures = selftest()
    for problem in failures:
        print(f"RULECHECK SELFTEST FAIL {problem}")
    violations = 0
    for rule in RULES:
        regex = re.compile(rule.pattern)
        for path in tracked(rule.files, rule.exclude):
            if options.paths and path not in options.paths:
                continue
            code = strip_comments((ROOT / path).read_text(encoding="utf-8", errors="replace"), Path(path).suffix)
            for number, line in enumerate(code.splitlines(), 1):
                if regex.search(line):
                    violations += 1
                    print(f"RULECHECK VIOLATION {rule.name} {path}:{number}: {line.strip()[:160]}\n  rule: {rule.why}")
    for path in tracked(("sim/*", "render/*", "core/*", "ui/*", "main.gd")):
        if options.paths and path not in options.paths:
            continue
        code = strip_comments((ROOT / path).read_text(encoding="utf-8", errors="replace"), Path(path).suffix)
        for decl_ln, mut_ln, decl, mut in check_packed_alias_mutations(code):
            violations += 1
            print(f"RULECHECK VIOLATION packed-array-alias-mutation {path}:{decl_ln} -> {mut_ln}: {decl} / {mut}\n"
                  "  rule: Packed*Array is copy-on-write; mutating a conditional alias leaves the source arrays untouched")
    if not options.paths or "native/build.sh" in options.paths:
        build_sh = strip_comments((ROOT / "native/build.sh").read_text(encoding="utf-8"), ".sh")
        for flag in REQUIRED_NATIVE_FLAGS:
            if flag not in build_sh:
                violations += 1
                print(f"RULECHECK VIOLATION native-required-flags native/build.sh: missing {flag}\n"
                      "  rule: native kernels must keep exact IEEE FP flags to match GDScript bit for bit")
    def source(path):
        return strip_comments((ROOT / path).read_text(encoding="utf-8", errors="replace"), Path(path).suffix)
    for path in tracked(TEMP_PASS_SHADERS):
        if options.paths and path not in options.paths:
            continue
        if misses_temp_pass(source(path), source):
            violations += 1
            print(f"RULECHECK VIOLATION temperature-pass {path}: is_temp_pass is never asked\n"
                  "  rule: the temperature camera draws it too, and would read its colour as a temperature")
    for gd, c, names in TWINS:
        if options.paths and gd not in options.paths and c not in options.paths:
            continue
        left, right = constants(gd), constants(c)
        for name, twin in names.items():
            if name not in left or twin not in right:
                violations += 1
                print(f"RULECHECK VIOLATION kernel-twins {name}: not a plain numeric constant in {gd if name not in left else c} any more")
            elif left[name] != right[twin]:
                violations += 1
                print(f"RULECHECK VIOLATION kernel-twins {gd} {name} = {left[name]!r} but {c} {twin} = {right[twin]!r}\n"
                      "  rule: both sides must stay identical; change them together")
    print(f"RULECHECK DONE rules={len(RULES) + 4} violations={violations + len(failures)}")
    return 1 if violations or failures else 0


if __name__ == "__main__":
    sys.exit(main())
