# learn.faiz.fyi

## Today I Learned subagent

Use [`til_writer`](.codex/agents/til_writer.toml) to draft or revise Today I Learned posts in `src/content/notes/`. Give it the relevant conversation, including earlier examples and corrections that shape the post. Use [How does an AI agent work?](src/content/notes/how-ai-agents-work.md) as the reference for teaching one question with a concrete example, short runnable code when useful, and distinct illustrations placed next to the ideas they explain.

Use the exact `TIL` tag in the frontmatter to list the post at `/til/`. Review the finished post and verify any runnable example and referenced images before calling it complete.

## Tutorial subagents

Use these project subagents for tutorials in `src/content/notes/`. Use the [PICO-8 platformer tutorial](src/content/notes/pico-8-platformer.md) for voice and code comments, and [Lantern Trail](src/content/notes/pico-8-lantern-trail.mdx) and [Signal Catch](src/content/notes/pico-8-signal-catch.mdx) for building up a project in runnable steps.

- [`tutorial_writer`](.codex/agents/tutorial_writer.toml) drafts or revises the walkthrough in a conversational voice and develops optional experiments.
- [`tutorial_code_commenter`](.codex/agents/tutorial_code_commenter.toml) adds or reviews comments for magic numbers, unfamiliar concepts, and tricky logic while preserving executable code.

Include the exact `Tutorial` tag in every tutorial’s frontmatter and keep any existing topic tags. The site uses this tag to list the walkthrough in the Tutorials section and at `/tutorials/`. Individual tutorials use their `/notes/<slug>/` URLs.

Teach one new idea at a time. Start with the smallest runnable example and build it up with short edits. Tell readers exactly where each edit goes, what they should see when they run it, and how the code produces that result. Trace tricky logic with concrete inputs and values. For a long finished example, link to a source file or download so the walkthrough stays focused on the steps.

Use the platformer tutorial’s callout styles where they help. Give a **Tip** for a shortcut or debugging move. Use **Good to know** for a platform behavior or subtle detail that helps explain the current step. Place each callout next to the step it supports, keep it short, and keep required instructions in the walkthrough.

Put optional experiments in a numbered list in a final **Try it yourself** section after the walkthrough and finished code. Give each experiment one list item. Point to a specific change, ask readers to predict or observe its effect, and say what to restore when relevant. Keep checks that verify the current build step next to that step.

When both agents need to edit the same tutorial, have the writer go first and the code commenter follow. Review the combined diff against the user's request. For new or rewritten walkthroughs, follow the edits in order and run each checkpoint when the project runtime is available.
