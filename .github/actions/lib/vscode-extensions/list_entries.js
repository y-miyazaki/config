#!/usr/bin/env node
//////////////////////////////////////
// Description:
//   Single definition of how VS Code extension entries are found and validated, shared by the
//   vscode-extensions-update-pins and vscode-extensions-audit actions.
//   Reads customizations.vscode.extensions (devcontainer.json) and recommendations (.vscode/extensions.json)
//   from JSON with comments; commented-out entries are ignored.
//
// Usage:
//   node list_entries.js [--files] [FILE...]
//   FILE arguments win; without them the newline-separated CONFIG_FILES environment variable is used;
//   when that is empty too, the standard locations that exist are used
//   (.devcontainer/devcontainer.json, .devcontainer.json, .devcontainer/*/devcontainer.json, .vscode/extensions.json).
//   --files prints the resolved file paths instead of the entries.
//
// Design Rules:
//   - A file path must not start with "-" or contain "..", and is made of [A-Za-z0-9._/@+-] (it reaches commands as an argument).
//   - An entry must be publisher.name or publisher.name@version; anything else fails the run.
//   - Entries are printed one per line, de-duplicated, in first-seen order.
//   - Errors go to stderr as ::error:: lines and the exit status is 1; stdout carries data only.
//
// Output:
//   Entries (or file paths with --files) on stdout.
//////////////////////////////////////
"use strict";

const fs = require("fs");
const path = require("path");

const ENTRY_PATTERN = /^[A-Za-z0-9-]+\.[A-Za-z0-9._-]+(@[A-Za-z0-9.+_-]+)?$/;
const PATH_PATTERN = /^[A-Za-z0-9._/@+-]+$/;
const STANDARD_FILES = [
    ".devcontainer/devcontainer.json",
    ".devcontainer.json",
    ".vscode/extensions.json",
];

// Remove comments and trailing commas without touching string contents.
function stripJsonc(src) {
    let out = "";
    let inString = false;
    let i = 0;
    while (i < src.length) {
        const c = src[i];
        const n = src[i + 1];
        if (inString) {
            out += c;
            if (c === "\\") {
                out += n === undefined ? "" : n;
                i += 2;
                continue;
            }
            if (c === '"') inString = false;
            i += 1;
            continue;
        }
        if (c === '"') {
            inString = true;
            out += c;
            i += 1;
        } else if (c === "/" && n === "/") {
            while (i < src.length && src[i] !== "\n") i += 1;
        } else if (c === "/" && n === "*") {
            i += 2;
            while (i < src.length && !(src[i] === "*" && src[i + 1] === "/"))
                i += 1;
            i += 2;
        } else if (c === ",") {
            let j = i + 1;
            while (j < src.length && /\s/.test(src[j])) j += 1;
            if (src[j] === "}" || src[j] === "]") {
                i += 1;
            } else {
                out += c;
                i += 1;
            }
        } else {
            out += c;
            i += 1;
        }
    }
    return out;
}

function standardFiles() {
    const files = [...STANDARD_FILES];
    if (fs.existsSync(".devcontainer")) {
        for (const entry of fs.readdirSync(".devcontainer", {
            withFileTypes: true,
        })) {
            if (entry.isDirectory())
                files.push(
                    path.join(".devcontainer", entry.name, "devcontainer.json"),
                );
        }
    }
    return files.filter((f) => fs.existsSync(f));
}

function checkPath(file) {
    if (
        file.startsWith("-") ||
        file.includes("..") ||
        !PATH_PATTERN.test(file)
    ) {
        return `file path must not start with "-" or contain ".." and is made of [A-Za-z0-9._/@+-]: ${file}`;
    }
    return "";
}

function resolveFiles(args) {
    const requested =
        args.length > 0 ? args : (process.env.CONFIG_FILES || "").split("\n");
    const files = requested.map((s) => s.trim()).filter(Boolean);
    return files.length > 0 ? files : standardFiles();
}

function main(argv) {
    const listFiles = argv.includes("--files");
    const files = resolveFiles(argv.filter((a) => a !== "--files"));
    let failed = false;

    for (const file of files) {
        const problem = checkPath(file);
        if (problem) {
            console.error(`::error::${problem}`);
            failed = true;
        }
    }
    if (failed) return 1;
    if (listFiles) {
        for (const file of files) console.log(file);
        return 0;
    }

    const entries = new Set();
    for (const file of files) {
        let json;
        try {
            json = JSON.parse(stripJsonc(fs.readFileSync(file, "utf8")));
        } catch (err) {
            console.error(`::error::cannot read ${file}: ${err.message}`);
            failed = true;
            continue;
        }
        const found = [
            ...((json.customizations &&
                json.customizations.vscode &&
                json.customizations.vscode.extensions) ||
                []),
            ...(json.recommendations || []),
        ];
        for (const entry of found) {
            if (typeof entry === "string" && ENTRY_PATTERN.test(entry)) {
                entries.add(entry);
            } else {
                console.error(
                    `::error::unsupported extension entry in ${file}: ${JSON.stringify(entry)}`,
                );
                failed = true;
            }
        }
    }
    if (failed) return 1;
    for (const entry of entries) console.log(entry);
    return 0;
}

process.exitCode = main(process.argv.slice(2));
