#!/usr/bin/env python3
"""Writes the App Store Connect key to the file named on the command line.

The secret can have been pasted as the whole .p8 file, without its first and last
lines, squashed onto one line, or base64-encoded. If it still isn't a key, this
says what's wrong with its shape, never what's in it.
"""
import base64
import os
import re
import subprocess
import sys


def key_text(text):
    text = text.replace("\\n", "\n")
    text = re.sub(r"-+\s*(BEGIN|END)[A-Z ]*-+", " ", text)
    return re.sub(r"[^A-Za-z0-9+/=]", "", text)


def decode(text):
    text = text.rstrip("=")
    try:
        return base64.b64decode(text + "=" * (-len(text) % 4))
    except ValueError:
        return b""


secret = os.environ["KEY_P8"]
body = key_text(secret)
raw = decode(body)
if b"PRIVATE KEY" in raw:
    body = key_text(raw.decode("ascii", "ignore"))
    raw = decode(body)

body = body.rstrip("=")
body += "=" * (-len(body) % 4)
with open(sys.argv[1], "w") as file:
    file.write("-----BEGIN PRIVATE KEY-----\n")
    file.write("\n".join(body[i:i + 64] for i in range(0, len(body), 64)))
    file.write("\n-----END PRIVATE KEY-----\n")

if subprocess.run(["openssl", "pkey", "-in", sys.argv[1], "-noout"], capture_output=True).returncode != 0:
    print("::error::ASC_KEY_P8 isn't a working key. It has %d characters on %d lines, %s a BEGIN line, and %s like a key inside. "
          "A real one has about 250 characters on 6 lines. Paste the whole AuthKey_....p8 file, opened in Notepad, into the secret again."
          % (len(secret), len(secret.strip().splitlines()), "with" if "BEGIN" in secret else "without", "looks" if raw[:1] == b"\x30" else "doesn't look"))
    sys.exit(1)
