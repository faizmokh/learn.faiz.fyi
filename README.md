# learn.faiz.fyi

Faiz’s personal learning notebook, built with Astro 7 and Bootstrap 6 Alpha 2.

## Run locally

Use Node.js 22.23.4 or later.

```sh
npm ci
npm run dev
```

Run `npm run check` for type diagnostics. Run `npm run build` to generate the static site in `dist/`, then `npm run preview` to serve that build locally.

## Publish

Push changes to [the GitHub repository](https://github.com/faizmokh/learn.faiz.fyi). GitHub Actions checks and builds pull requests targeting `main`. A successful build on `main` publishes the generated files in `dist/` to the `learn-faiz-fyi` Worker at https://learn.faiz.fyi.

For the initial deployment, add `CLOUDFLARE_ACCOUNT_ID` and `CLOUDFLARE_API_TOKEN` in the repository’s **Settings → Secrets and variables → Actions**. Use the **Edit Cloudflare Workers** token template, scoped to the hosting account and the `faiz.fyi` zone. [Cloudflare authentication instructions](https://developers.cloudflare.com/workers/ci-cd/external-cicd/github-actions/)

To republish the current version, open **Actions → Check and publish site → Run workflow** and select `main`.

## Add a note

1. Generate a draft with your preferred AI tool and review the text and examples.
2. Save it as a kebab-case `.md` file in `src/content/notes/`. Use `.mdx` if you want to embed a practice activity.
3. Add a title and description in the frontmatter. Tags are optional.

```markdown
---
title: A topic to learn
description: A short summary for the notes library.
tags: [Example]
---

Start the note here.
```

A file named `a-topic-to-learn.md` appears in the library and at `/notes/a-topic-to-learn/`. Rebuild the site to include a new or edited note in the static output.

Add the `Tutorial` tag to list a walkthrough in the Tutorials section and on `/tutorials/`.

Add the `TIL` tag to list a short learning note in the Today I Learned section and on `/til/`.

Set the language on a fenced code block to enable syntax highlighting. Add line numbers or ranges in braces after the language to highlight changes. For example, start a fence with `` ```lua {2,5-7} `` to highlight line 2 and lines 5 through 7. Line numbers start at 1 within each block.

## Add practice to an MDX note

Import the Astro components after the note’s frontmatter and give each activity a distinct `id` on the page.

- `Quiz` takes `questions` with a `prompt`, an array of `options`, a zero-based `correctIndex`, and an `explanation`.
- `Flashcards` takes `cards` with a `prompt` and an `answer` per card.

All practice runs in the browser. Reloading the page starts a fresh session.
