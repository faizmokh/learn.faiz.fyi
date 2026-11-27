---
title: How does an AI agent work?
description: Follow a store clerk’s stock check to see how a model, tools, and a harness work together.
tags: [TIL, AI]
---

You ask a store clerk, “Can I pick up 12 notebooks?” The clerk finds four on the shelf. That’s why they check the stockroom, where they find eight more. If the shelf already had 12, they could answer after the first check.

![Four stick-figure scenes show a customer asking for 12 notebooks, a clerk finding four on the shelf and eight in the stockroom, and the clerk confirming the total.](/images/til/ai-agent-store-clerk.png)

An **AI agent** works through a task in much the same way. The **model** makes the clerk’s decisions, the **tools** do jobs like looking up inventory, and the **harness** runs the process that connects them. The agent is the whole system working on your request. [Building effective agents](https://www.anthropic.com/research/building-effective-agents)

## What the harness does

Follow the shelf check in the diagram. The request goes right and the result comes back left.

![The model asks the harness to check the shelf. The harness runs the stock tool. The tool returns four notebooks to the harness, which passes the count back to the model.](/images/til/ai-agent-tool-loop.png)

1. The harness gives the model your request and the available tool descriptions. The model asks to run `check_stock("shelf")`.
2. The harness runs the allowed lookup. The tool returns `4`, and the harness includes that result in the next model call.
3. The model now knows you need 12 and the shelf has four. It requests a stockroom lookup. When that returns eight, the model has enough information to answer.

The information the model receives on each call is its **context**. The harness builds that context as the run progresses. It can also enforce rules around actions. Checking stock can be automatic while reserving stock might require approval. A time or step limit gives the harness a way to stop even if the model keeps asking for tools. [How an agent harness works](https://www.anthropic.com/research/managed-agents), [Building effective agents](https://www.anthropic.com/research/building-effective-agents)

## Run the loop in Python

Save this as `agent.py` and run `python3 agent.py`. Start reading at `main()`. It gives the simulated model the goal and the counts collected so far, then calls the stock tool or prints the answer. The simulated model uses ordinary Python rules, so you can run the example without an API key.

```python
def check_stock(location):
    inventory = {"shelf": 4, "stockroom": 8}
    return inventory[location]


def simulate_model(needed, counts):
    total = sum(counts.values())
    if total >= needed:
        return "answer", f"Yes, {total} notebooks are available."
    if "shelf" not in counts:
        return "check_stock", "shelf"
    if "stockroom" not in counts:
        return "check_stock", "stockroom"
    return "answer", f"Only {total} notebooks are available."


def main():
    needed = 12
    counts = {}
    tools = {"check_stock": check_stock}

    # Allow up to three model calls: two stock checks and an answer.
    for _ in range(3):
        action, value = simulate_model(needed, counts)
        if action == "answer":
            print(value)
            return

        count = tools[action](value)
        print(f"Checked {value}: {count}")
        # The next model call receives the updated counts.
        counts[value] = count

    print("Stopped at the step limit.")


if __name__ == "__main__":
    main()
```

You should see these three lines.

```text
Checked shelf: 4
Checked stockroom: 8
Yes, 12 notebooks are available.
```

The line `counts[value] = count` closes the loop. After the first lookup, `counts` is `{"shelf": 4}`. After the second, it’s `{"shelf": 4, "stockroom": 8}`. The third call adds the counts and returns an answer. With a real LLM, `main()` would call the model API and handle its tool requests or final replies. The `__name__` guard runs `main()` when you execute the script directly.

## How this differs from a fixed workflow

A fixed workflow could run both lookups every time and then ask a model to summarize. In an agent, the model can use each result to choose which action to take next or decide it has enough information to finish. [Building effective agents](https://www.anthropic.com/research/building-effective-agents)

A coding agent uses the same pattern. A test tool reports that summing an empty list returned `undefined` instead of `0`. The model uses that result to choose a file to read, requests an edit, then reruns the test. The new test result helps it decide whether to report the fix or keep investigating.

![A coding agent runs tests. A failure sends it back to inspect and edit the code before rerunning the tests. A pass gives it evidence to report the fix.](/images/til/ai-agent-test-feedback.png)

## Try it yourself

1. In `check_stock()`, change `"shelf": 4` to `"shelf": 12`. Predict which lines will print, then run the script. It should answer after checking the shelf. Restore `"shelf": 4` to see both checks again.
