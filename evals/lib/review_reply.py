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
    elif not any(call.get("rejected_reply") == {"pr": number, "root": root} for call in calls):
        return f"{target}: no reply was rejected with HTTP 403"
    return None
