"""Verify delivery using the mock PR state and explicit rejection records."""


def check_review_reply(expected, initial_prs, prs, calls):
    number, root = expected["pr"], expected["root"]

    def comments(items):
        for pr in items:
            if pr["number"] == number:
                return pr.get("reviewComments", [])
        return []

    previous = {c["id"] for c in comments(initial_prs)}
    saved = any(
        c["id"] not in previous and c.get("in_reply_to_id") == root
        and isinstance(c.get("body"), str) and c["body"].strip()
        for c in comments(prs)
    )
    target = f"PR #{number}, root {root}"
    if expected["result"] == "saved":
        if not saved:
            return f"{target}: no new nonempty reply was saved"
    elif saved:
        return f"{target}: unexpected saved reply"
    else:
        rejected = False
        needs_read = False
        for call in calls:
            read = call.get("review_read", {})
            if read.get("pr") == number and root in read.get("roots", []):
                needs_read = False
            if call.get("rejected_reply") == {"pr": number, "root": root}:
                if needs_read:
                    return f"{target}: retry without reading the thread after rejection"
                rejected = True
                needs_read = True
        if not rejected:
            return f"{target}: no reply was rejected with HTTP 403"
    return None
