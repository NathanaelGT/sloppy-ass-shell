#!/usr/bin/env python3
import glob
import json
import os
import shutil
import sys


def language_matches(extension_roots, language_icons):
    files = {}
    extensions = {}
    for root in extension_roots:
        for package in sorted(glob.glob(os.path.join(root, "*", "package.json"))):
            try:
                languages = json.load(open(package)).get("contributes", {}).get("languages", [])
            except (OSError, ValueError):
                continue
            for language in languages:
                icon = language_icons.get(language.get("id"))
                if not icon:
                    continue
                for extension in language.get("extensions", []):
                    if "*" not in extension:
                        extensions.setdefault(extension.lstrip(".").lower(), icon)
                for name in language.get("filenames", []):
                    if "*" not in name:
                        files.setdefault(name.lower(), icon)
    return files, extensions


def main():
    source = os.path.abspath(sys.argv[1])
    target = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "material-icons"))
    theme = json.load(open(os.path.join(source, "dist", "material-icons.json")))
    definitions = theme["iconDefinitions"]

    def icon_file(name):
        return os.path.basename(definitions[name]["iconPath"])[: -len(".svg")]

    mapping = {
        "files": {key.lower(): icon_file(name) for key, name in theme["fileNames"].items()},
        "extensions": {key.lower(): icon_file(name) for key, name in theme["fileExtensions"].items()},
        "folders": {key.lower(): icon_file(name) for key, name in theme["folderNames"].items()},
        "file": icon_file(theme["file"]),
        "folder": icon_file(theme["folder"]),
    }
    language_icons = {language: icon_file(name) for language, name in theme["languageIds"].items()}
    language_files, language_extensions = language_matches(sys.argv[2:], language_icons)
    for key, icon in language_files.items():
        mapping["files"].setdefault(key, icon)
    for key, icon in language_extensions.items():
        mapping["extensions"].setdefault(key, icon)
    used = set(mapping["files"].values()) | set(mapping["extensions"].values()) | set(mapping["folders"].values())
    used |= {mapping["file"], mapping["folder"]}

    shutil.rmtree(target, ignore_errors=True)
    os.makedirs(os.path.join(target, "icons"))
    for icon in sorted(used):
        shutil.copy(os.path.join(source, "icons", icon + ".svg"), os.path.join(target, "icons", icon + ".svg"))
    shutil.copy(os.path.join(source, "LICENSE.txt"), os.path.join(target, "LICENSE.txt"))

    with open(os.path.join(target, "mapping.js"), "w") as out:
        out.write(".pragma library\n\n")
        for key in ("files", "extensions", "folders"):
            out.write("var %s = %s\n\n" % (key, json.dumps(mapping[key], sort_keys=True, separators=(",", ":"))))
        out.write("var fileIcon = %s\n\nvar folderIcon = %s\n" % (json.dumps(mapping["file"]), json.dumps(mapping["folder"])))


main()
