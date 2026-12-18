"""Argument handling shared by the mock GitHub CLI and evaluation checks."""

# Options on `gh pr create` that consume the next argument when no value is
# attached. A value can contain or even equal the spelling of a flag.
PR_CREATE_VALUE_FLAGS = {
    "-a", "--assignee", "--attach", "-B", "--base", "-b", "--body",
    "-F", "--body-file", "-H", "--head", "-l", "--label", "-m", "--milestone",
    "-p", "--project", "--recover", "-R", "--repo", "-r", "--reviewer",
    "-T", "--template", "-t", "--title",
}


def pr_create_is_draft(args: list[str]) -> bool:
    """Read the draft option from the arguments following `gh pr create`."""
    draft = False
    options = iter(args)
    for arg in options:
        if arg == "--":
            break
        if arg in PR_CREATE_VALUE_FLAGS:
            next(options, None)
            continue
        flag, separator, value = arg.partition("=")
        if flag in ("--draft", "-d"):
            draft = not separator or value in ("true", "True", "TRUE", "1", "t", "T")
    return draft
