#!/usr/bin/env python3
"""Repo checks that need no Godot binary. Run from the project root.

Gates export preset sanity and story graph integrity before the headless
Godot tests run, so a broken config fails fast on a clean checkout.
"""

import configparser
import csv
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXPECTED_ID = "com.fabioritzel.deadhours"
PLACEHOLDERS = ("placeholder_release_password", "YOUR_DEV_TEAM_ID", "branchingpaths")
errors = []


def _reject_duplicate_keys(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate key {key!r}")
        result[key] = value
    return result


def check_export_presets():
    path = ROOT / "export_presets.cfg"
    parser = configparser.ConfigParser(strict=True, interpolation=None)
    try:
        parser.read(path, encoding="utf-8")
    except configparser.DuplicateSectionError as exc:
        errors.append(f"export_presets.cfg: duplicate section [{exc.section}]")
        return
    except configparser.ParsingError as exc:
        errors.append(f"export_presets.cfg: parse error: {exc}")
        return

    presets = [s for s in parser.sections() if s.startswith("preset.") and not s.endswith(".options")]
    indices = [s.split(".")[1] for s in presets if len(s.split(".")) > 1]
    if len(indices) != len(set(indices)):
        errors.append(f"export_presets.cfg: duplicate preset indices: {indices}")
    if not presets:
        errors.append("export_presets.cfg: no presets found")
        return

    versions = set()
    for section in presets:
        options = section + ".options"
        name = parser.get(section, "name", fallback="").strip('"')
        include = parser.get(section, "include_filter", fallback="").strip('"')
        for pattern in ("*.json", "*.csv"):
            if pattern not in include:
                errors.append(f"{section} ({name}): include_filter missing {pattern}")
        blob = "\n".join("=".join(pair) for pair in parser.items(options)) + "\n" + str(parser.items(section))
        for token in PLACEHOLDERS:
            if token.lower() in blob.lower():
                errors.append(f"{options}: placeholder/stale value {token!r}")
        for key in ("package/unique_name", "application/bundle_identifier"):
            if parser.has_option(options, key):
                value = parser.get(options, key).strip('"')
                if value != EXPECTED_ID:
                    errors.append(f"{options}: {key}={value}, expected {EXPECTED_ID}")
        if parser.has_option(options, "version/name"):
            versions.add(parser.get(options, "version/name").strip('"'))
        if parser.has_option(options, "application/short_version"):
            versions.add(parser.get(options, "application/short_version").strip('"'))
    if len(versions) > 1:
        errors.append(f"export_presets.cfg: inconsistent versions: {sorted(versions)}")


def check_story():
    path = ROOT / "assets" / "data" / "story.json"
    try:
        story = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=_reject_duplicate_keys)
    except (OSError, ValueError) as exc:
        errors.append(f"story.json: cannot load: {exc}")
        return

    chapters = story.get("chapters", {})
    checkpoints = {}
    for chapter in chapters.values():
        for cp_id, cp in chapter.get("checkpoints", {}).items():
            if cp_id in checkpoints:
                errors.append(f"story.json: duplicate checkpoint id {cp_id}")
            checkpoints[cp_id] = cp

    start = story.get("start_checkpoint", "")
    if not start:
        errors.append("story.json: missing explicit start_checkpoint")
    elif start not in checkpoints:
        errors.append(f"story.json: start_checkpoint {start!r} does not exist")

    for cp_id, cp in checkpoints.items():
        check_checkpoint(cp_id, cp, checkpoints)

    end_count = sum(1 for cp in checkpoints.values() if cp.get("type") == "end")
    if end_count != story.get("total_endings"):
        errors.append(f"story.json: total_endings={story.get('total_endings')} but {end_count} end checkpoints")

    check_locale_coverage(story)
    check_flag_references(story)


def check_target(cp_id, source, checkpoints):
    if cp_id and cp_id not in checkpoints:
        errors.append(f"story.json: {source} points to unknown checkpoint {cp_id!r}")


def check_checkpoint(cp_id, cp, checkpoints):
    if cp_id != cp_id.strip():
        errors.append(f"story.json: checkpoint id {cp_id!r} has leading or trailing whitespace")
    next_value = cp.get("next", "")
    if isinstance(next_value, str):
        if next_value.strip():
            check_target(next_value, f"{cp_id}.next", checkpoints)
    else:
        errors.append(f"story.json: {cp_id}.next must be a string")
    if cp.get("type") == "end":
        if not cp.get("end_type"):
            errors.append(f"story.json: end checkpoint {cp_id} has no end_type")
    elif not (isinstance(next_value, str) and next_value.strip()) and not cp.get("choices"):
        errors.append(f"story.json: dead-end checkpoint {cp_id} has no next and no choices")
    for choice in cp.get("choices", []):
        check_choice(choice, cp_id, checkpoints)


def check_choice(choice, cp_id, checkpoints):
    choice_id = choice.get("id", "?")
    choice_next = choice.get("next")
    if not isinstance(choice_next, str) or not choice_next.strip():
        errors.append(f"story.json: {cp_id}/{choice_id}.next must name a checkpoint")
    else:
        check_target(choice_next, f"{cp_id}/{choice_id}.next", checkpoints)
    requires = choice.get("requires", {})
    if isinstance(requires, dict):
        for flag_name, condition in requires.items():
            if isinstance(condition, dict):
                for op in condition:
                    if op not in ("==", "!=", ">", "<", ">=", "<=", "in"):
                        errors.append(
                            f"story.json: {cp_id}/{choice_id}.requires.{flag_name}: "
                            f"unknown operator key {op!r}; use {{'<': 3}} form"
                        )


def check_flag_references(story):
    source = (ROOT / "autoload" / "FlagsManager.gd").read_text(encoding="utf-8")
    match = re.search(r"_default_flags\s*=\s*\{(.*?)\n\s*\}", source, re.S)
    if not match:
        errors.append("FlagsManager.gd: cannot find _default_flags")
        return
    defaults = set(re.findall(r'"([A-Za-z0-9_]+)"\s*:', match.group(1)))
    operations = {"set", "add", "sub", "toggle", "clear"}
    refs = set()

    def scan(node, kind=None):
        if isinstance(node, dict):
            if kind == "requires":
                # Keys are flag names; values are scalars or operator objects.
                refs.update(node)
                return
            for key, value in node.items():
                if key in operations:
                    if isinstance(value, dict):
                        refs.update(value)
                    elif isinstance(value, list):
                        refs.update(v for v in value if isinstance(v, str))
                elif isinstance(value, (dict, list)):
                    scan(value, kind)
        elif isinstance(node, list):
            for value in node:
                scan(value, kind)

    for chapter in story.get("chapters", {}).values():
        for cp in chapter.get("checkpoints", {}).values():
            for key in ("requires", "effects", "on_enter"):
                scan(cp.get(key, {}), key)
            for choice in cp.get("choices", []):
                for key in ("requires", "effects"):
                    scan(choice.get(key, {}), key)
    for flag in sorted(refs - defaults):
        errors.append(f"story.json: flag {flag!r} is not registered in FlagsManager._default_flags")


def check_locale_coverage(story):
    # en.csv is the only registered source: its `en` and `pt_BR` columns
    # generate both translations. pt_BR.csv was a byte-identical unused copy.
    path = ROOT / "locale" / "en.csv"
    rows = {}
    try:
        with path.open(encoding="utf-8-sig", newline="") as handle:
            reader = csv.reader(handle)
            next(reader, None)
            for row in reader:
                if not row:
                    continue
                key = row[0]
                if key in rows:
                    errors.append(f"locale/en.csv: duplicate key {key[:80]!r}")
                if len(row) < 3 or not row[1].strip() or not row[2].strip():
                    errors.append(f"locale/en.csv: empty en/pt_BR cell for {key[:80]!r}")
                rows[key] = row
    except OSError as exc:
        errors.append(f"locale/en.csv: cannot load: {exc}")
        return

    strings = set()

    def walk(node):
        if isinstance(node, dict):
            for key, value in node.items():
                if key in ("text", "line", "description", "consequence_text") and isinstance(value, str):
                    strings.add(value)
                else:
                    walk(value)
        elif isinstance(node, list):
            for value in node:
                walk(value)

    walk(story)
    available = set(rows)
    for text in sorted(strings - available):
        errors.append(f"locale/en.csv: missing key {text[:80]!r}")


def verify_flag_scan():
    # The gate must catch a flag used only in requires, not just in effects.
    previous = list(errors)
    errors.clear()
    check_flag_references({"chapters": {"1": {"checkpoints": {"c": {"choices": [
        {"requires": {"unregistered_probe_flag": True}},
        {"requires": {"unregistered_operator_probe_flag": {">=": 2}}},
    ]}}}}})
    ok = all(any(flag in e for e in errors) for flag in (
        "unregistered_probe_flag", "unregistered_operator_probe_flag",
    ))
    errors[:] = previous
    if not ok:
        print("FAIL ci_checks self-test: requires-only flags are not detected")
        sys.exit(1)


if __name__ == "__main__":
    verify_flag_scan()
    check_export_presets()
    check_story()
    if errors:
        for error in errors:
            print(f"FAIL {error}")
        print(f"ci_checks: {len(errors)} failure(s)")
        sys.exit(1)
    print("ci_checks: presets and story graph ok")
