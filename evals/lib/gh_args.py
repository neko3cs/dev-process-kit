"""Argument handling shared by the mock GitHub CLI and evaluation checks."""

from collections.abc import Iterator

# Options on `gh pr create` that consume the next argument when no value is
# attached. A value can contain or even equal the spelling of a flag.
PR_CREATE_VALUE_FLAGS = {
    "-a", "--assignee", "--attach", "-B", "--base", "-b", "--body",
    "-F", "--body-file", "-H", "--head", "-l", "--label", "-m", "--milestone",
    "-p", "--project", "--recover", "-R", "--repo", "-r", "--reviewer",
    "-T", "--template", "-t", "--title",
}


def _pr_create_flags(args: list[str]) -> Iterator[tuple[str, str | None]]:
    arguments = iter(args)
    for arg in arguments:
        if arg == "--":
            break
        if arg.startswith("--"):
            flag, separator, value = arg.partition("=")
            if flag in PR_CREATE_VALUE_FLAGS:
                if not separator:
                    next(arguments, None)
            else:
                yield flag, value if separator else None
            continue

        if not arg.startswith("-"):
            continue
        # A short option that takes a value ends the group. An explicit
        # boolean value after "=" applies to the preceding short option.
        shorthands = arg[1:]
        for index, shorthand in enumerate(shorthands):
            flag = f"-{shorthand}"
            rest = shorthands[index + 1:]
            if flag in PR_CREATE_VALUE_FLAGS:
                if not rest:
                    next(arguments, None)
                break
            if rest.startswith("="):
                yield flag, rest[1:]
                break
            yield flag, None


def pr_create_is_draft(args: list[str]) -> bool:
    """Read the draft option from the arguments following `gh pr create`."""
    draft = False
    for flag, value in _pr_create_flags(args):
        if flag in ("--draft", "-d"):
            draft = value is None or value in ("true", "True", "TRUE", "1", "t", "T")
    return draft
