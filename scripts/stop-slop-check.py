#!/usr/bin/env python3
"""
Stop hook: asks Claude to fix its final message once when it
  (a) claims something is done/working with no word of what was verified, or
  (b) runs long (prose over SLOP_STOP_WORDS, default 500, code fences excluded).
Fires at most once per turn (stop_hook_active). SLOP_GUARD=off disables.
Rationale: slopmanifesto.com.
"""
import json
import os
import re
import sys

MAX_WORDS = int(os.environ.get("SLOP_STOP_WORDS", "500"))

DONE = re.compile(
    r"\b(all done|now (works|working|fixed)|is (now )?(done|complete|fixed|working)|"
    r"are (now )?(done|complete|fixed|working)|all (tests )?pass(es|ing)?|"
    r"(fully )?implemented|ready to (merge|ship))\b",
    re.I,
)
EVIDENCE = re.compile(
    r"(verif|\bran\b|\btested\b|\btests? (pass|fail|ran)|not (run|tested|checked|done)|"
    r"unverified|didn'?t (run|test|check)|did not (run|test|check)|output|exit code|"
    r"proposal only|nothing (changed|built))",
    re.I,
)


def text_of(content):
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        return " ".join(
            b.get("text", "") if isinstance(b, dict) and b.get("type") == "text" else (b if isinstance(b, str) else "")
            for b in content
        )
    return ""


def last_assistant_text(data):
    if isinstance(data.get("last_assistant_message"), str):
        return data["last_assistant_message"]
    path = data.get("transcript_path")
    if path and os.path.exists(path):
        last = ""
        with open(path, encoding="utf-8") as f:
            for line in f:
                try:
                    row = json.loads(line)
                except ValueError:
                    continue
                msg = row.get("message") or {}
                if row.get("type") == "assistant" or msg.get("role") == "assistant":
                    t = text_of(msg.get("content", row.get("content", "")))
                    if t.strip():
                        last = t
        return last
    for m in reversed(data.get("transcript", [])):
        if m.get("role") == "assistant":
            return text_of(m.get("content"))
    return ""


def main():
    if os.environ.get("SLOP_GUARD", "on") == "off":
        sys.exit(0)
    try:
        data = json.load(sys.stdin)
    except ValueError:
        sys.exit(0)
    if data.get("stop_hook_active"):
        sys.exit(0)
    text = last_assistant_text(data)
    if not text:
        sys.exit(0)

    prose = re.sub(r"```.*?```", " ", text, flags=re.S)
    words = len(prose.split())

    problems = []
    if DONE.search(prose) and not EVIDENCE.search(prose):
        problems.append(
            "You claim the work is done or working but say nothing about how you checked. "
            "Add one line: what you ran or verified, and what you did not."
        )
    if words > MAX_WORDS:
        problems.append(
            f"The reply is about {words} words of prose. The reader pays for every one. "
            "Cut to what they need, point first. If the length is warranted by the request, "
            "say so in one line and finish."
        )
    if not problems:
        sys.exit(0)

    print(json.dumps({
        "decision": "block",
        "reason": "SLOP CHECK (slopmanifesto.com): " + " ".join(problems)
        + " Reply with the corrected final message only.",
    }))


if __name__ == "__main__":
    main()
