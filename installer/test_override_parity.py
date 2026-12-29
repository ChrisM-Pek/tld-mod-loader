#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Test differentiel : logique override.cfg de installer/install.sh vs portage de install.ps1.

Le portage Python ci-dessous reproduit ligne a ligne Add-ModLoaderToOverrideText et
Remove-ModLoaderFromOverrideText de installer/install.ps1 (PowerShell 5.1). Le script genere
des fichiers override.cfg aleatoires (sections, cles, commentaires, lignes ModLoader en double
ou indentees, lignes blanches, LF/CRLF/CR, saut de ligne final ou non), lance install.sh dans
un dossier temporaire puis compare octet pour octet (installation, puis desinstallation).

Aucun fichier du jeu ni du dossier utilisateur reel n'est touche.
Usage : python3 installer/test_override_parity.py [nombre_de_cas]
"""

import os
import random
import re
import shutil
import subprocess
import sys
import tempfile

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
INSTALL = os.path.join(SCRIPT_DIR, "install.sh")
MODLINE = 'ModLoader="*user://mod_loader/mod_loader.gd"'
MODPAT = re.compile(r'^\s*ModLoader\s*=\s*"\*user://mod_loader/mod_loader\.gd"\s*$')
ANYSEC = re.compile(r'^\s*\[[^\[\]]+\]\s*(?:;.*)?$')


def newline_style(text):
    if not text:
        return "\r\n"
    if "\n" in text:
        return "\r\n" if "\r\n" in text else "\n"
    return "\r\n"


def line_list(text):
    if not text:
        return []
    norm = text.replace("\r\n", "\n").replace("\r", "\n")
    if norm.endswith("\n"):
        norm = norm[:-1]
    return norm.split("\n")


def join_raw_lines(lines, eol):
    if not lines:
        return ""
    return eol.join(lines) + eol


def section_range(lines, name):
    header = re.compile(r'^\s*\[' + re.escape(name) + r'\]\s*(?:;.*)?$')
    start = -1
    for i, line in enumerate(lines):
        if header.match(line):
            start = i
            break
    if start < 0:
        return None
    end = len(lines)
    for j in range(start + 1, len(lines)):
        if ANYSEC.match(lines[j]):
            end = j
            break
    return start, end


def add_modloader(text):
    eol = newline_style(text)
    lines = line_list(text)
    rng = section_range(lines, "autoload_prepend")
    changed = False
    if rng is not None:
        start, end = rng
        hits = [i for i in range(start + 1, end) if MODPAT.match(lines[i])]
        if not hits:
            insert_after = start
            for i in range(end - 1, start, -1):
                if lines[i].strip():
                    insert_after = i
                    break
            lines.insert(insert_after + 1, MODLINE)
            changed = True
        elif len(hits) > 1:
            for k in reversed(hits[1:]):
                del lines[k]
            changed = True
    else:
        if lines and lines[-1].strip():
            lines.append("")
        lines.append("[autoload_prepend]")
        lines.append(MODLINE)
        changed = True
    return join_raw_lines(lines, eol), changed


def remove_modloader(text):
    eol = newline_style(text)
    lines = line_list(text)
    original_count = len(lines)
    rng = section_range(lines, "autoload_prepend")
    changed = False
    if rng is not None:
        start, end = rng
        removed = 0
        for i in range(end - 1, start, -1):
            if MODPAT.match(lines[i]):
                del lines[i]
                removed += 1
        if removed > 0:
            changed = True
            end_after = end - removed
            has_content = any(lines[i].strip() for i in range(start + 1, end_after))
            if not has_content:
                del lines[start:end_after]
                if end == original_count:
                    while lines and not lines[-1].strip():
                        lines.pop()
    return join_raw_lines(lines, eol), changed


def main():
    cases = 300
    if len(sys.argv) > 1:
        try:
            cases = int(sys.argv[1])
        except ValueError:
            print("Nombre de cas invalide : %s" % sys.argv[1], file=sys.stderr)
            return 2
    if not os.path.isfile(INSTALL):
        print("install.sh introuvable : %s" % INSTALL, file=sys.stderr)
        return 2

    rng = random.Random(42)
    pieces = [
        "[video]", "fps=1", "", "  ", "[autoload_prepend]", "[autoload_prepend] ; c",
        "Other=1", MODLINE, "  " + MODLINE, "[audio]", "master=0.5", "; comment",
        "[autoload_prepend]x",
    ]

    failures = 0
    for it in range(cases):
        lines = [rng.choice(pieces) for _ in range(rng.randint(0, 9))]
        eol = rng.choice(["\n", "\r\n"])
        text = eol.join(lines)
        if rng.random() < 0.7:
            text += eol
        if rng.random() < 0.1:
            text = text.replace("\r\n", "\r")

        tmp = tempfile.mkdtemp(prefix="tld-vibe-parity.")
        try:
            override = os.path.join(tmp, "override.cfg")
            with open(override, "wb") as f:
                f.write(text.encode("utf-8"))

            # --- installation ---
            expected_add, changed_add = add_modloader(text)
            if not changed_add:
                expected_add = text  # install.ps1 ne reecrit pas le fichier si Changed=false
            res = subprocess.run([INSTALL, "--root", tmp], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            with open(override, "rb") as f:
                got_add = f.read().decode("utf-8")
            if res.returncode != 0 or got_add != expected_add:
                failures += 1
                print("ECHEC installation cas %d\n  entree : %r\n  attendu: %r\n  obtenu : %r (code %d)" % (
                    it, text, expected_add, got_add, res.returncode))
                continue

            # --- desinstallation ---
            expected_rem, changed_rem = remove_modloader(expected_add)
            if not changed_rem:
                expected_rem = expected_add
            res = subprocess.run([INSTALL, "--root", tmp, "--uninstall"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            exists = os.path.exists(override)
            if expected_rem == "":
                ok = (not exists)  # install.sh supprime override.cfg vide
                got_rem = "<supprime>" if not exists else open(override, "rb").read().decode("utf-8")
            else:
                ok = exists
                got_rem = open(override, "rb").read().decode("utf-8") if exists else "<absent>"
                ok = ok and got_rem == expected_rem
            if res.returncode != 0 or not ok:
                failures += 1
                print("ECHEC desinstallation cas %d\n  avant : %r\n  attendu: %r\n  obtenu : %r (code %d)" % (
                    it, expected_add, expected_rem, got_rem, res.returncode))
        finally:
            shutil.rmtree(tmp, ignore_errors=True)

    print("%d/%d cas identiques a install.ps1 (installation + desinstallation), %d echec(s)" % (
        cases - failures, cases, failures))
    return 0 if failures == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
