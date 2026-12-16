"""Inspect Claude Code stream-json output for glossary evaluation scenarios."""

import json
import re


GH_COMMAND = re.compile(
    r"""(?<![\w.-])gh(?:\.(?:exe|cmd))?["']?(?:\s+|\s*,\s*["'])(?:api|issue|label|pr|repo|search|status)\b""",
    re.IGNORECASE,
)


def inspect_glossary_trace(path, glossary, before_github):
    """Return the final answer and any failure in the required read order."""
    events = [
        json.loads(line)
        for line in path.read_text(encoding="utf-8-sig").splitlines()
        if line.strip()
    ]
    answer = next(
        (event.get("result", "") for event in reversed(events) if event["type"] == "result"),
        "",
    )
    lines = [line for line in glossary.splitlines() if line.strip()]
    read_index = gh_index = None
    for index, event in enumerate(events):
        if event["type"] not in {"assistant", "user"}:
            continue
        parts = event["message"]["content"]
        if not isinstance(parts, list):
            continue
        for part in parts:
            if before_github and part["type"] == "tool_use" and gh_index is None:
                arguments = part.get("input", {})
                command = arguments.get("command") if isinstance(arguments, dict) else None
                if isinstance(command, str) and GH_COMMAND.search(command):
                    gh_index = index
            if part["type"] != "tool_result" or part.get("is_error") or read_index is not None:
                continue
            content = part.get("content", "")
            if isinstance(content, list):
                content = "\n".join(block["text"] for block in content if block["type"] == "text")
            if not isinstance(content, str):
                continue
            offset = 0
            for line in lines:
                position = content.find(line, offset)
                if position < 0:
                    break
                offset = position + len(line)
            else:
                if lines:
                    read_index = index
    if read_index is None:
        return answer, "glossary_read: no successful tool result contained the full glossary"
    if before_github and gh_index is None:
        return answer, "glossary_read: could not locate the first GitHub command in the trace"
    if gh_index is not None and gh_index <= read_index:
        return answer, "glossary_read: the first GitHub command preceded the glossary read"
    return answer, None
