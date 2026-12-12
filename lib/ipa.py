import plistlib, re, sys, zipfile
from pathlib import Path

def validate(path):
    with zipfile.ZipFile(path) as z:
        roots = [n for n in z.namelist() if re.fullmatch(r'Payload/[^/]+\.app/Info\.plist', n)]
        if len(roots) != 1:
            raise ValueError("Expected exactly one main app")
        info = plistlib.loads(z.read(roots[0]))
        if not info.get("CFBundleIdentifier") or not info.get("CFBundleExecutable"):
            raise ValueError("Missing app metadata")
        if z.testzip():
            raise ValueError("Archive CRC error")
        return info

if __name__ == "__main__":
    try:
        validate(Path(sys.argv[1]))
    except (OSError, ValueError, zipfile.BadZipFile, IndexError, plistlib.InvalidFileException) as e:
        print(f"Invalid IPA: {type(e).__name__}", file=sys.stderr)
        sys.exit(1)
