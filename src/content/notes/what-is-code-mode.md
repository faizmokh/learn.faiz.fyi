---
title: What is Code Mode?
description: Follow a chef’s tomato run to see how an AI agent uses a short program to call tools and handle the results.
tags: [TIL, AI]
---

A chef needs two kilos of tomatoes at $5 per kilo or less. They send a runner to check the market. The runner calls back. “Sold out.” The chef says, “Try the grocer.” The runner calls again. “They have three kilos at $4 per kilo.” Now the chef has an answer.

The chef could write down the rule before the runner leaves. “Check the market first. If it has enough tomatoes at the right price, tell me. Otherwise, try the grocer. If neither shop works, let me know.” The runner still checks both shops this time. The chef gives one set of instructions and hears back once.

![A chef and runner talk by phone beside an empty crate. In the next panel the runner follows a checklist at a stall with tomatoes.](/images/til/code-mode-tomato-runner.webp)

## When the checklist is code

In an AI agent, the chef is the **model**, the shop lookup is a **tool**, and the runner is the environment that carries out the model’s instructions. With direct tool calls, the model receives a tool result and can use it to decide what to call next. In **Code Mode**, the model writes a short program that calls the tools and branches on their results. A sandbox runs that program and sends its result back to the model. [How Code Mode works](https://developers.cloudflare.com/agents/tools/codemode/how-it-works/)

![The model sends code to the sandbox. Two shop results feed into the program, and one result goes back up to the model.](/images/til/code-mode-tool-results.webp)

The model can write the fallback rule up front. During the run, the program reads the market result, checks the grocer, and returns the offer that meets the rule. An agent that has to check dozens of results can work the same way. The program handles repetitive decisions, and the model has fewer round trips and less data to read. [Anthropic’s programmatic tool calling examples](https://www.anthropic.com/research/advanced-tool-use)

## Run the tomato check

Save this as `tomato_run.py` and run `python3 tomato_run.py`. Start at `main()`. It runs the checklist and prints the result. The Python program stands in for code the model would write, and `check_shop()` simulates a tool by reading two made-up offers.

```python
def check_shop(shop):
    offers = {
        "Market": (0, 5),
        "Grocer": (3, 4),
    }
    return offers[shop]


def find_tomatoes(needed_kg, max_price_per_kg):
    for shop in ("Market", "Grocer"):
        kilos, price_per_kg = check_shop(shop)
        if kilos >= needed_kg and price_per_kg <= max_price_per_kg:
            return f"{shop} has {kilos} kg at ${price_per_kg}/kg."

    return "Neither shop has enough tomatoes within budget."


def main():
    print(find_tomatoes(needed_kg=2, max_price_per_kg=5))


if __name__ == "__main__":
    main()
```

The market has `0` kilos, so the condition fails and the loop moves on. The grocer has `3` kilos at `$4` per kilo, so both conditions pass and the program returns this line.

```text
Grocer has 3 kg at $4/kg.
```

Change the market’s offer from `(0, 5)` to `(2, 5)` and run it again. You’ll see `Market has 2 kg at $5/kg.` The `return` ends the search as soon as the market qualifies, so the grocer lookup never runs.

## Where this helps an agent

- **Checking builds across 20 repositories.** The program looks up the latest build on `main` in each repo. If the build failed, it uses that build’s ID to fetch the log, then returns the repo name and the first error it finds. A passing build skips the log lookup.
- **Finding time for a meeting.** The program compares three calendars to find 30-minute windows when everyone is free. It checks room availability for those windows and returns up to three times with a room. The model can present those options without reading every calendar entry.

The model still has to write the right rule. If you meant release builds and it checks `main`, the program will check the wrong branch in all 20 repositories.

## Who introduced Code Mode?

Cloudflare’s Kenton Varda and Sunil Pai introduced the approach under the name **Code Mode** on September 26, 2025. Their version exposed tools from the Model Context Protocol (MCP), a standard for connecting agents to external tools, as functions the model could call from generated code. Earlier work explored the broader idea. The 2024 **CodeAct** paper by Xingyao Wang and colleagues used executable Python as a way for models to take actions. [Cloudflare’s announcement](https://blog.cloudflare.com/code-mode/) · [CodeAct paper](https://proceedings.mlr.press/v235/wang24h.html)
