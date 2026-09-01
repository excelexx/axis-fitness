"""Compare Tools/*Shim.swift stand-in types against the real declarations.

See check-shim-drift.sh for why this exists and why the rule is asymmetric.
Run through that script, which sets the working directory.
"""

import re
import sys
from pathlib import Path

SHIMS = ["Tools/VaultShim.swift", "Tools/UIShim.swift"]

# `/// Mirrors <path>` on the line(s) immediately above a declaration opts it in.
MARKER = re.compile(r"^\s*///\s*Mirrors\s+(\S+?)\s*$")
DECL = re.compile(r"^\s*(?:public\s+)?(struct|enum)\s+(\w+)")
# A stored property. `{` on the line means computed or observed; skip those.
PROPERTY = re.compile(r"^\s*(var|let)\s+(\w+)\s*:\s*([^={]+?)\s*(=\s*.+)?$")
CASE = re.compile(r"^\s*case\s+(.+)$")


def body_of(source, start):
    """Lines of the declaration beginning at `start`, to its closing brace."""
    depth = 0
    lines = []
    for index in range(start, len(source)):
        line = source[index]
        if index > start:
            lines.append(line)
        depth += line.count("{") - line.count("}")
        if index > start and depth <= 0:
            break
    return lines[:-1] if lines else []


def find_declaration(source, kind, name):
    for index, line in enumerate(source):
        match = DECL.match(line)
        if match and match.group(1) == kind and match.group(2) == name:
            return index
    return None


def fields(body):
    """(name, required) per stored property, in declaration order.

    Swift's memberwise initialiser defaults an optional `var` to nil but not an
    optional `let`, so `let x: T?` is required and `var x: T?` is not.

    Only declarations at the top level of the type body count. Without the depth
    guard a local `let` inside a method reads as a stored property: this fired on
    `FaceLandmarkOverlay`, whose `previewPoint(_:in:mirrored:)` declares
    `let renderedWidth: Double` and `let renderedHeight: Double` before assigning
    them in a branch. The gate then demanded two fields the real type does not
    have, and the only way to satisfy it would have been to invent them in the
    shim -- which is the false pass this whole file exists to prevent, arriving
    through the front door.
    """
    found = []
    depth = 0
    for line in body:
        stripped = line.lstrip()
        opening = depth
        depth += line.count("{") - line.count("}")
        if stripped.startswith("//"):
            continue
        # `opening` is the depth the line began at: a property declaration sits
        # directly in the type body, at 0.
        if opening != 0:
            continue
        match = PROPERTY.match(line)
        if not match:
            continue
        binding, name, type_text, default = match.groups()
        if "static" in line or "lazy" in line:
            continue
        optional = type_text.rstrip().endswith("?") or type_text.startswith("Optional<")
        required = default is None and not (optional and binding == "var")
        found.append((name, required))
    return found


def cases(body):
    found = []
    for line in body:
        match = CASE.match(line)
        if not match:
            continue
        for name in match.group(1).split(","):
            name = name.split("=")[0].split("(")[0].strip()
            if name:
                found.append(name)
    return found


def main():
    problems = []
    checked = 0

    for shim_path in SHIMS:
        shim_file = Path(shim_path)
        if not shim_file.exists():
            continue
        shim = shim_file.read_text().splitlines()

        for index, line in enumerate(shim):
            decl = DECL.match(line)
            if not decl:
                continue
            # Walk back over the doc comment for the marker.
            target = None
            back = index - 1
            while back >= 0 and shim[back].lstrip().startswith("///"):
                marker = MARKER.match(shim[back])
                if marker:
                    target = marker.group(1)
                    break
                back -= 1
            if not target:
                continue

            kind, name = decl.group(1), decl.group(2)
            where = f"{shim_path}:{index + 1} {kind} {name}"
            checked += 1

            real_file = Path(target)
            if not real_file.exists():
                problems.append(f"{where}: mirrors {target}, which does not exist")
                continue

            real = real_file.read_text().splitlines()
            start = find_declaration(real, kind, name)
            if start is None:
                problems.append(f"{where}: no {kind} {name} in {target}")
                continue

            shim_body = body_of(shim, index)
            real_body = body_of(real, start)

            if kind == "enum" and not fields(real_body):
                shim_cases, real_cases = cases(shim_body), cases(real_body)
                extra = [c for c in shim_cases if c not in real_cases]
                if extra:
                    problems.append(
                        f"{where}: case(s) the real enum does not have: "
                        + ", ".join(extra))
                continue

            shim_fields = fields(shim_body)
            real_fields = fields(real_body)
            shim_names = [n for n, _ in shim_fields]
            real_names = [n for n, _ in real_fields]

            # Fatal: a field here that the real type does not have.
            extra = [n for n in shim_names if n not in real_names]
            if extra:
                problems.append(
                    f"{where}: field(s) the real type does not have: "
                    + ", ".join(extra)
                    + "  (a call passing these compiles here and fails there)")

            # Fatal: a required real field that is missing here.
            missing = [n for n, required in real_fields
                       if required and n not in shim_names]
            if missing:
                problems.append(
                    f"{where}: required real field(s) missing: "
                    + ", ".join(missing)
                    + "  (a call omitting these compiles here and fails there)")

            # Fatal: right names, wrong order — memberwise init is positional.
            common_shim = [n for n in shim_names if n in real_names]
            common_real = [n for n in real_names if n in shim_names]
            if common_shim != common_real and not extra and not missing:
                problems.append(
                    f"{where}: declared in a different order from the real type"
                    f"  (here {common_shim}, there {common_real})")

    if not checked:
        print("No shim type carries a `/// Mirrors <path>` marker — nothing checked.")
        return 1

    for problem in problems:
        print(f"  FAIL  {problem}")
    if problems:
        print(f"\n{len(problems)} drift(s) across {checked} mirrored type(s).")
        return 1

    print(f"OK — {checked} mirrored type(s) match their real declarations.")
    print("Not covered: types with no marker, and field types (names and "
          "requiredness only).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
