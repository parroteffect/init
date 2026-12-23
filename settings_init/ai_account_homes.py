"""Resolve launcher directories at install time. Never read or copy credentials."""
import argparse
import json
from pathlib import Path


def resolve_homes(config=None):
    default = Path(__file__).resolve().parents[2] / "usage_tracker" / "accounts.toml"
    path = (config or default).expanduser().resolve()
    accounts = []
    if config is not None or path.is_file():
        try:
            import tomllib
        except ImportError:
            raise SystemExit("Reading accounts.toml requires Python 3.11+.")
        with path.open("rb") as stream:
            accounts = tomllib.load(stream)["account"]

    homes = {}
    for tool in ("codex", "claude"):
        entries = [a for a in accounts if a["type"] == tool]
        for index, suffix in enumerate(("a", "b")):
            name = f"{tool}-{suffix}"
            home = Path.home() / ("." + (tool if index == 0 else name))
            if index < len(entries):
                raw = entries[index]["home"]
                if not isinstance(raw, str) or not raw.strip():
                    raise ValueError(f"Invalid home for {name}")
                home = path.parent / Path(raw).expanduser()
            if any(c in str(home) for c in "\r\n\t"):
                raise ValueError(f"Invalid path for {name}")
            if home.resolve() in (other.resolve() for other in homes.values()):
                raise ValueError(f"{name} shares a home with another launcher: {home}")
            homes[name] = home
    return homes


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("config", nargs="?", type=Path)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    try:
        homes = resolve_homes(args.config)
    except (OSError, KeyError, ValueError, TypeError, RuntimeError) as error:
        parser.error(str(error))
    if args.json:
        print(json.dumps(homes, default=str))
    else:
        for name, home in homes.items():
            print(f"{name}\t{home}")
