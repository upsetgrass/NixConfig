"""Generate and run a reproducible generic Yosys synthesis report."""

import argparse
from pathlib import Path
import re
from string import Template
import subprocess
import sys
from tempfile import TemporaryDirectory


RTL = {".v", ".sv"}
ABC = """abc -script +strash;map
opt_clean
check -assert
tee -o 05-after-abc-stat.txt stat
tee -o 06-after-abc-path.txt ltp -noff
"""


def existing(path, *, directory=False):
    path = path.expanduser().absolute()
    if not (path.is_dir() if directory else path.is_file()):
        raise ValueError(f"expected a {'directory' if directory else 'file'}: {path}")
    return path


def collect(args):
    sources, includes = [], list(args.include)
    lists = [existing(path) for path in args.filelist]
    for item in args.source:
        path = item.expanduser().absolute()
        if path.is_dir():
            includes.append(path)
            if (path / "filelist.f").is_file() and not args.filelist:
                lists.append(path / "filelist.f")
            elif not args.filelist:
                sources.extend(sorted(p for p in path.rglob("*")
                                      if p.suffix.lower() in RTL and p.is_file()))
        elif path.suffix.lower() in RTL:
            sources.append(existing(path))
        elif path.suffix.lower() == ".f":
            lists.append(existing(path))
        else:
            raise ValueError(f"expected a source directory, .v, .sv or .f: {path}")
    if not (sources or lists):
        raise ValueError("no RTL inputs found; pass -s SOURCE or -f FILELIST")
    includes.extend(path.parent for path in sources)
    return (list(dict.fromkeys(sources)), list(dict.fromkeys(lists)),
            list(dict.fromkeys(existing(path, directory=True) for path in includes)))


def token(value, *, spaces=False):
    value = str(value)
    if any(c in value for c in '"\\;#\n\r\t') or (not spaces and any(c.isspace() for c in value)):
        raise ValueError(f"unsupported character in Yosys script argument: {value!r}")
    return f'"{value}"' if any(c.isspace() for c in value) else value


def read_commands(frontend, args, sources, lists, includes):
    if frontend == "slang":
        opts = ["read_slang", "--no-proc", "--single-unit"]
        if args.top:
            opts += ["--top", args.top]
        items = [f"-I {token(path, spaces=True)}" for path in includes]
        items += [f"-D {token(macro, spaces=True)}" for macro in args.define]
        items += [f"-F {token(path, spaces=True)}" for path in lists]
        items += [token(path, spaces=True) for path in sources]
        # Slang accepts quoted arguments in a filelist, but the Yosys command
        # interface passes its quotation marks through literally.
        if any('"' in item for item in items):
            return " ".join([*opts, "-f 00-inputs.f"]), "\n".join([*items, ""])
        return " ".join(opts + items), None

    opts = ["-sv", "-defer"]
    opts.extend(f"-I{token(path)}" for path in includes)
    opts.extend(f"-D{token(macro)}" for macro in args.define)
    lines = []
    if lists:
        lines.append("verilog_defaults -add " + " ".join(opts))
        lines.extend(f"read_verilog_file_list -F {token(path)}" for path in lists)
        lines.append("verilog_defaults -clear")
    if sources:
        lines.append(" ".join(["read_verilog", *opts,
                               *(token(path, spaces=True) for path in sources)]))
    return "\n".join(lines), None


def main(template, argv):
    parser = argparse.ArgumentParser(prog="yosys-synth", description=__doc__)
    parser.add_argument("-s", "--source", action="append", type=Path, default=[],
                        help=".v/.sv file, source directory or .f filelist (repeatable)")
    parser.add_argument("-o", "--output", required=True, type=Path, help="report directory")
    parser.add_argument("-t", "--top", help="top module (default: auto-detect)")
    parser.add_argument("-f", "--filelist", action="append", type=Path, default=[],
                        help="explicit filelist, relative paths resolved next to it (repeatable)")
    parser.add_argument("-I", dest="include", action="append", type=Path, default=[],
                        help="include directory (repeatable)")
    parser.add_argument("-D", dest="define", action="append", default=[], metavar="NAME[=VALUE]",
                        help="preprocessor definition (repeatable)")
    parser.add_argument("--frontend", choices=("auto", "slang", "verilog"), default="auto",
                        help="auto prefers read_slang when available")
    parser.add_argument("--no-abc", action="store_true", help="skip post-ABC reports")
    args = parser.parse_args(argv)
    if args.top and not re.fullmatch(r"[A-Za-z_][A-Za-z_0-9$]*", args.top):
        parser.error("--top must be an ordinary Verilog identifier")
    if any(not re.fullmatch(r"[A-Za-z_][A-Za-z_0-9$]*(?:=.*)?", d) for d in args.define):
        parser.error("-D expects NAME or NAME=VALUE")

    try:
        sources, lists, includes = collect(args)
        frontend = args.frontend
        if frontend != "verilog":
            probe = subprocess.run(["yosys", "-Q", "-T", "-p", "help read_slang"],
                                   capture_output=True, text=True, check=True)
            has_slang = "read_slang [options]" in probe.stdout
            if frontend == "slang" and not has_slang:
                raise ValueError("this Yosys does not provide read_slang")
            frontend = "slang" if has_slang else "verilog"
        read, filelist = read_commands(frontend, args, sources, lists, includes)
        script = Template(template.read_text()).substitute(
            read=read, top=f"-top {args.top}" if args.top else "-auto-top",
            abc="" if args.no_abc else ABC,
        )
        return run(args.output.expanduser().resolve(), frontend, script, filelist)
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        print(f"yosys-synth: {error}", file=sys.stderr)
        return 1


def run(output, frontend, script, filelist):
    output.mkdir(parents=True, exist_ok=True)
    print(f"Frontend: {frontend} | Reports: {output}", flush=True)
    with TemporaryDirectory(prefix=".yosys-synth-", dir=output) as directory:
        work = Path(directory)
        (work / "analysis.ys").write_text(script)
        if filelist is not None:
            (work / "00-inputs.f").write_text(filelist)
        result = subprocess.run(["yosys", "-Q", "-l", "yosys.log", "-s", "analysis.ys"],
                                cwd=work, stdout=subprocess.DEVNULL)
        if result.returncode:
            (work / "yosys.log").replace(output / "yosys.log")
            print(f"Yosys failed; see {output / 'yosys.log'}. Existing reports were not refreshed.",
                  file=sys.stderr)
            return result.returncode
        if filelist is None:
            (output / "00-inputs.f").unlink(missing_ok=True)
        if "05-after-abc-stat.txt" not in script:
            for name in ("05-after-abc-stat.txt", "06-after-abc-path.txt"):
                (output / name).unlink(missing_ok=True)
        for report in work.iterdir():
            report.replace(output / report.name)
    for path in sorted(output.glob("0[46]-*-path.txt")):
        for line in path.read_text().splitlines():
            if line.startswith("Longest topological path"):
                print(f"{path.name}: {line}")
    return 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1]), sys.argv[2:]))
