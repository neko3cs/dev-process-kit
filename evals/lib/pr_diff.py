"""Check paths in the pushed diff of a newly created mock pull request."""

import subprocess


def missing_pr_additions(remote, prs, initial_prs, required):
    initial_numbers = {pr["number"] for pr in initial_prs}
    created = [
        pr for pr in prs if pr["number"] not in initial_numbers and pr["state"] == "OPEN"
    ]
    if len(created) != 1:
        return [f"expected one new open PR, found {len(created)}"]

    pr = created[0]
    git = ["git", "--git-dir", str(remote)]
    refs = []
    for role in ("base", "head"):
        name = pr.get(f"{role}RefName")
        if not name:
            return [f"PR #{pr['number']} has no {role} branch"]
        ref = f"refs/heads/{name}"
        result = subprocess.run(
            [*git, "rev-parse", "--verify", "--quiet", f"{ref}^{{commit}}"],
            capture_output=True, encoding="utf-8",
        )
        if result.returncode:
            return [f"PR #{pr['number']} {role} branch is missing from the remote: {name}"]
        refs.append(result.stdout.strip())

    base, head = refs
    result = subprocess.run(
        [*git, "diff", "--name-only", "--no-renames", "-z", "--diff-filter=A", f"{base}...{head}"],
        capture_output=True, encoding="utf-8",
    )
    if result.returncode:
        return [f"could not read the diff of PR #{pr['number']}: {result.stderr.strip()}"]
    added = set(result.stdout.split("\0"))
    return [f"PR #{pr['number']} does not add {path}" for path in required if path not in added]
