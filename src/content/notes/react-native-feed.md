---
title: Find out why a React Native list is slow
description: Build Feed, a deliberately slow list, then measure it and fix it with FlatList, memo, React Compiler, FlashList, and paging.
tags: [Tutorial, React Native, iOS]
---

You’ll build **Feed**, a list of made-up posts that starts out slow on purpose. You’ll measure it, find one cause at a time, and check that each fix did something.

![Feed in the iOS simulator. The line above the posts says that liking one took 12 ms and 1 row render.](/images/react-native/feed.png)

This is tutorial 7 in [React Native for iOS developers](/notes/react-native-for-ios-developers/). You should be comfortable with components, props, and `useState`, which [Sip](/notes/react-native-sip/) covers. You’ll need a Mac with Xcode 26.4 or later, an iOS simulator, and Node 22.13 or later.

Watch the **row render counts**. They should match mine closely, and they explain the times. The timings come from single runs in a simulator on a busy Mac, and they moved by a third or more between runs. Read them as “long” or “short”, not as a benchmark.

## Build the slow version

### 1. Create the project

Run these in Terminal. When `reset-project` asks whether to keep the example files, answer `n`.

```sh
npx create-expo-app@latest feed --template default@sdk-58
cd feed
npm run reset-project
npx expo install @shopify/flash-list
```

The template turns on **React Compiler**, which fixes some of these problems for you. Turn it off for now so you can see them. In `app.json`, change this line.

```json
      "reactCompiler": false
```

Create `src/posts.ts`. It makes the same posts on every run, with no server.

```ts
export type Post = {
  id: string;
  author: string;
  body: string;
  postedAt: number;
  liked: boolean;
};

const AUTHORS = ['Aina', 'Ben', 'Chong', 'Devi', 'Elif', 'Farid', 'Grace', 'Hugo'];
const OPENERS = ['Tried', 'Finished', 'Gave up on', 'Finally understood', 'Rewrote', 'Broke'];
const SUBJECTS = ['the bread recipe', 'my bike brakes', 'chapter nine', 'the garden shed', 'a parser'];
const ENDINGS = ['before lunch.', 'for the third time.', 'with a borrowed drill.', 'in the rain.'];

// The same seed gives the same numbers on every run, so your feed matches mine.
function makeRandom(seed: number) {
  let state = seed;
  return () => {
    // A linear congruential generator. The constants are a standard choice.
    state = (state * 48271) % 2147483647;
    return state / 2147483647;
  };
}

export function makePosts(count: number): Post[] {
  const random = makeRandom(7);
  const pick = (words: string[]) => words[Math.floor(random() * words.length)];
  const start = Date.UTC(2026, 0, 1);

  return Array.from({ length: count }, (_, index) => ({
    id: String(index),
    author: pick(AUTHORS),
    body: `${pick(OPENERS)} ${pick(SUBJECTS)} ${pick(ENDINGS)}`,
    // Each post is 47 minutes older than the one before it.
    postedAt: start - index * 47 * 60_000,
    liked: false,
  }));
}
```

### 2. Measure a list that draws everything

Create `src/meter.tsx`. It times an action and counts how many rows render because of it.

```tsx
import { useEffect, useState } from 'react';
import { StyleSheet, Text } from 'react-native';

let rowRenders = 0;
let show = (_text: string) => {};

// An effect without a dependency array runs after every render of its component.
export function useCountRender() {
  useEffect(() => {
    rowRenders += 1;
  });
}

export function measure(label: string, action: () => void) {
  rowRenders = 0;
  const start = performance.now();
  action();
  // This waits in line behind React's work, so it runs once the JS thread is free.
  setTimeout(() => {
    const ms = Math.round(performance.now() - start);
    const text = `${label}: ${ms} ms, ${rowRenders} row renders`;
    console.log(text);
    show(text);
  }, 0);
}

export function Meter() {
  const [text, setText] = useState('Nothing measured yet');

  useEffect(() => {
    show = setText;
  }, []);

  return <Text style={styles.text}>{text}</Text>;
}

const styles = StyleSheet.create({
  text: { padding: 12, textAlign: 'center', fontVariant: ['tabular-nums'], color: '#1d3b34' },
});
```

To **render** is to call your component function. React then compares what it returned with last time and changes only the native views that differ. It’s like SwiftUI calling `body`. A render that changes nothing on screen still costs the call and the comparison.

`measure` runs the action, which only asks React for an update. React does that work next, and the `setTimeout` callback waits behind it. The result covers JavaScript, React, and layout. It leaves out the time UIKit takes to draw.

Create `src/post-row.tsx`.

```tsx
import { Image } from 'expo-image';
import { Pressable, StyleSheet, Text, View } from 'react-native';

import { useCountRender } from '@/meter';
import type { Post } from '@/posts';

type Props = {
  post: Post;
  onLike: () => void;
};

export function PostRow({ post, onLike }: Props) {
  useCountRender();
  const date = new Intl.DateTimeFormat('en-GB', { dateStyle: 'medium', timeStyle: 'short' });

  return (
    <View style={styles.row}>
      <Image source={require('@/assets/images/icon.png')} style={styles.avatar} />
      <View style={styles.text}>
        <Text style={styles.author}>{post.author}</Text>
        <Text style={styles.body}>{post.body}</Text>
        <Text style={styles.date}>{date.format(post.postedAt)}</Text>
      </View>
      <Pressable accessibilityLabel="Like" accessibilityRole="button" hitSlop={12} onPress={onLike}>
        <Text style={styles.like}>{post.liked ? '♥' : '♡'}</Text>
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', alignItems: 'center', gap: 12, padding: 14 },
  avatar: { width: 44, height: 44, borderRadius: 22 },
  text: { flex: 1, gap: 2 },
  author: { fontSize: 16, fontWeight: '600', color: '#1d3b34' },
  body: { fontSize: 16, color: '#1d3b34' },
  date: { fontSize: 13, color: '#587069' },
  like: { fontSize: 26, color: '#b3261e' },
});
```

Replace all of `src/app/_layout.tsx`.

```tsx
import { Stack } from 'expo-router';

export default function RootLayout() {
  return (
    <Stack>
      <Stack.Screen name="index" options={{ title: 'Feed', headerTransparent: false }} />
    </Stack>
  );
}
```

Replace all of `src/app/index.tsx`.

```tsx
import { useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';

import { Meter, measure } from '@/meter';
import { PostRow } from '@/post-row';
import { makePosts } from '@/posts';

const COUNT = 1000;

export default function FeedScreen() {
  const [posts, setPosts] = useState(() => makePosts(COUNT));
  const [isOpen, setIsOpen] = useState(false);

  function handleLike(id: string) {
    measure('Like', () => {
      setPosts(posts.map((post) => (post.id === id ? { ...post, liked: !post.liked } : post)));
    });
  }

  return (
    <View style={styles.screen}>
      <Meter />
      <Pressable
        accessibilityRole="button"
        onPress={() => measure(isOpen ? 'Close' : 'Open', () => setIsOpen(!isOpen))}
        style={styles.button}
      >
        <Text style={styles.buttonText}>{isOpen ? 'Close' : 'Open'}</Text>
      </Pressable>
      {isOpen && (
        <ScrollView>
          {posts.map((post) => (
            <PostRow key={post.id} post={post} onLike={() => handleLike(post.id)} />
          ))}
        </ScrollView>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: '#f1f7f4' },
  button: {
    marginHorizontal: 16,
    marginBottom: 8,
    padding: 12,
    borderRadius: 12,
    alignItems: 'center',
    backgroundColor: '#1f6b57',
  },
  buttonText: { fontSize: 17, fontWeight: '600', color: 'white' },
});
```

Start the app with `npx expo start`, then press <kbd>i</kbd> to open it in Expo Go on the simulator. Tap **Open**, wait for the list, then tap the first heart. The line at the top changes each time, and Terminal logs the same text.

```text
Open: 992 ms, 1000 row renders
Like: 607 ms, 1000 row renders
```

Both numbers have a story. `ScrollView` builds every row up front, like a `UIStackView` with 1,000 arranged subviews. And liking one post rendered all 1,000 rows again.

### 3. See the two threads

Your JavaScript runs on its own thread. UIKit stays on the main thread, which React Native calls the **UI thread**. To see what that means, block one of them.

In `src/app/index.tsx`, add this above the `return`.

```tsx
  function handleFreeze() {
    const end = performance.now() + 3000;
    while (performance.now() < end) {
      // Spin. JavaScript can do nothing else until this loop ends.
    }
  }
```

Add this below `<Meter />`.

```tsx
      <Text onPress={handleFreeze} style={{ padding: 12, textAlign: 'center' }}>
        Freeze JavaScript for 3 seconds
      </Text>
```

Tap **Open**, then the freeze line, and right away scroll the list and tap **Close**. The list scrolls normally, because `UIScrollView` does that on the UI thread. **Close** does nothing until the three seconds are up, because its `onPress` is JavaScript.

Now press <span class="key-chord"><kbd>Cmd</kbd><span class="key-chord-join">+</span><kbd>D</kbd></span> in the simulator and choose **Toggle performance monitor**. If nothing appears, choose it once more. Drag the monitor down out of the way and freeze again. The **UI** graph stays near 60 fps. The **JS** graph drops to the bottom once the freeze ends and the monitor can report it.

That’s how to read a stutter. If JS drops, look at your components and handlers. If UI drops, look at how many views you have and how heavy they are.

Delete the `handleFreeze` function and its `Text`, and close the monitor.

### 4. Move slow work out of render

`PostRow` builds a new `Intl.DateTimeFormat` on every render. As with `DateFormatter`, making one is expensive and using one is cheap.

In `src/post-row.tsx`, add this above `export function PostRow`.

```tsx
// Built once, when this file loads. Building one takes far longer than using it.
const dateFormat = new Intl.DateTimeFormat('en-GB', { dateStyle: 'medium', timeStyle: 'short' });
```

Delete the `const date` line inside the function. Then replace the date’s `Text`.

```tsx
        <Text style={styles.date}>{dateFormat.format(post.postedAt)}</Text>
```

Reload by pressing <kbd>r</kbd> in Terminal, then open the list and like a post. Both times came down in my runs, but the counts are still 1,000, so the bigger problem is still there.

### 5. Check a production build of the JavaScript

Development builds do extra checking. Before you spend a day on a slow screen, see how it does without that. Stop the server with <span class="key-chord"><kbd>Ctrl</kbd><span class="key-chord-join">+</span><kbd>C</kbd></span> and start it like this.

```sh
npx expo start --no-dev --minify
```

Press <kbd>i</kbd> and repeat both taps. Logs don’t reach Terminal in this mode, so read the line on screen.

| 1,000 rows, one run | Development | Production |
| --- | --- | --- |
| Open | 909 ms | 418 ms |
| Like | 490 ms | 254 ms |

Production was clearly faster and still too slow to feel instant. The row counts are the same in both modes, which makes them the better thing to fix. For a final answer, test a release build on the oldest phone you support. A simulator runs on your Mac’s processor.

Stop the server and start it again with `npx expo start`.

## Do less work

### 6. Only build the rows you can see

`FlatList` works more like `UITableView`. It builds the rows near the screen and adds more as you scroll.

In `src/app/index.tsx`, replace the `react-native` import and the `COUNT` line. You can afford all 5,000 posts now.

```tsx
import { FlatList, Pressable, StyleSheet, Text, View } from 'react-native';
```

```tsx
const COUNT = 5000;
```

Replace the whole `ScrollView`, including the `map` inside it.

```tsx
        <FlatList
          data={posts}
          keyExtractor={(post) => post.id}
          renderItem={({ item }) => <PostRow post={item} onLike={() => handleLike(item.id)} />}
        />
```

Open the list, wait a few seconds, and like a post.

```text
Open: 64 ms, 10 row renders
Like: 64 ms, 77 row renders
```

Five times the posts, and it still opens far sooner. `FlatList` draws 10 rows first and fills in several screens’ worth while you read. That’s why liking a post a few seconds later rendered 77.

### 7. Only render the row that changed

One post changed and 77 rows rendered. When a component’s state changes, React renders it and everything inside it. `memo` changes that for one component. It skips the render if every prop is the same as last time.

“The same” means `===`. For objects and functions, that asks whether it’s the same instance, like `===` on Swift classes. Look at what a row receives after a like.

| Prop | Row you liked | Every other row |
| --- | --- | --- |
| `post` | New object from `{ ...post }` | Same object as before |
| `onLike` | New arrow function | New arrow function |

`onLike` is new for everyone, so `memo` alone would skip nothing. Pass every row the same function and let the row supply its ID.

In `src/post-row.tsx`, add this import above the `react-native` one.

```tsx
import { memo } from 'react';
```

Change `onLike` in `Props`.

```tsx
  onLike: (id: string) => void;
```

Replace the `export function PostRow` line.

```tsx
export const PostRow = memo(function PostRow({ post, onLike }: Props) {
```

Replace the `Pressable` line.

```tsx
      <Pressable accessibilityLabel="Like" accessibilityRole="button" hitSlop={12} onPress={() => onLike(post.id)}>
```

Then close the `memo` call. Replace the `}` at the end of the component, just above `const styles`, with this.

```tsx
});
```

In `src/app/index.tsx`, replace the `react` import.

```tsx
import { useCallback, useState } from 'react';
```

Replace the whole `handleLike` function. `useCallback` returns the same function on every render.

```tsx
  const handleLike = useCallback((id: string) => {
    measure('Like', () => {
      setPosts((current) =>
        current.map((post) => (post.id === id ? { ...post, liked: !post.liked } : post)),
      );
    });
  }, []);
```

Finally, replace the `renderItem` line.

```tsx
          renderItem={({ item }) => <PostRow post={item} onLike={handleLike} />}
```

Reload, open the list, and like two posts.

```text
Like: 19 ms, 1 row renders
```

`setPosts` now receives a function. The old version read `posts` from the render that created it. A function that lives across renders would keep reading that first list, and a second like would undo the first. `current` is always the latest value.

<aside class="note-callout note-callout--tip" aria-label="Asking React why">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
    <path d="M9 18h6m-5 4h4m-5-7c0-1-.5-1.7-1.4-2.5a6 6 0 1 1 8.8 0c-.9.8-1.4 1.5-1.4 2.5" />
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Tip</p>
    <p>When you don’t have a counter, press <kbd>j</kbd> in the Terminal tab running Expo to open <a href="https://reactnative.dev/docs/react-native-devtools">React Native DevTools</a>. Its <strong>Profiler</strong> panel records component renders and how long they took. Start a recording, do the slow thing, and stop. I used the counter here and didn’t record a profile.</p>
  </div>
</aside>

### 8. Let the compiler do it

React Compiler rewrites your components as they’re bundled so they reuse values, functions, and JSX whose inputs haven’t changed. You get `useCallback` without writing it.

In `app.json`, change the line back.

```json
      "reactCompiler": true
```

In `src/app/index.tsx`, go back to the shorter import and a plain function.

```tsx
import { useState } from 'react';
```

```tsx
  function handleLike(id: string) {
    measure('Like', () => {
      setPosts((current) =>
        current.map((post) => (post.id === id ? { ...post, liked: !post.liked } : post)),
      );
    });
  }
```

Stop and restart `npx expo start`, because the server reads `app.json` when it starts. It prints **React Compiler enabled**. Open the app again and like a post. It still says `1 row renders`.

I also tried it without `memo`, and the count went back to 77. The compiler lets a row reuse work from its last render, but the row still ran. `renderItem` is a function you hand to the list, and each call makes a new `<PostRow>`. So let the compiler replace `useCallback` and `useMemo`, and keep `memo` on list rows. The counter will tell you if you need it.

## Handle a long feed

### 9. Recycle rows

`FlatList` creates views for each new row and throws old ones away. It never reuses them. `FlashList` keeps a small pool and gives each row new props, like `dequeueReusableCell`.

In `src/app/index.tsx`, add this import at the top.

```tsx
import { FlashList } from '@shopify/flash-list';
```

Remove `FlatList` from the `react-native` import.

```tsx
import { Pressable, StyleSheet, Text, View } from 'react-native';
```

Then change the tag.

```tsx
        <FlashList
```

The feed looks the same, and opening it didn’t get noticeably faster for me. The difference shows up when you scroll. I logged each time a row was created, opened the feed, and flicked it twice. The `FlatList` total depends on how far you flick.

| Rows created | After opening | After two flicks |
| --- | --- | --- |
| `FlatList` | 77 | 103 to 134 |
| `FlashList` | 12 | 14 |

Recycling has the same trap as table view cells. State inside a row stays with the view, so it can turn up on a different post. Keep it in your data, the way `liked` is. If it has to live in the row, use FlashList’s `useRecyclingState`, which resets when the post changes.

<aside class="note-callout" aria-label="Image sizes">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>The avatar file is 1024 × 1024 pixels. Decoded at 4 bytes a pixel, that’s about 4 MB for a 44-point circle. <code>expo-image</code> scales images down to the size of their view by default, but it still has to download and decode the big one. Ask your server for thumbnails. When rows show different remote images, also set <code>recyclingKey={{post.id}}</code> so a reused row doesn’t flash the previous picture.</p>
  </div>
</aside>

### 10. Load a page at a time

A real feed comes from a server in pages. Create `src/server.ts` to stand in for one.

```ts
import { makePosts, type Post } from '@/posts';

const PAGE_SIZE = 20;
const everyPost = makePosts(5000);

// Stands in for a server that takes 800 ms to answer.
export async function fetchPosts(offset: number): Promise<Post[]> {
  await new Promise((resolve) => setTimeout(resolve, 800));
  return everyPost.slice(offset, offset + PAGE_SIZE);
}
```

Replace all of `src/app/index.tsx`. The **Open** button is gone, since the feed now loads by itself.

```tsx
import { FlashList } from '@shopify/flash-list';
import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, StyleSheet, View } from 'react-native';

import { Meter, measure } from '@/meter';
import { PostRow } from '@/post-row';
import type { Post } from '@/posts';
import { fetchPosts } from '@/server';

export default function FeedScreen() {
  const [posts, setPosts] = useState<Post[]>([]);
  const [hasMore, setHasMore] = useState(true);
  const nextOffset = useRef(0);
  // True from the start, because the effect below loads the first page.
  const isLoading = useRef(true);

  useEffect(() => {
    fetchPosts(0).then((page) => {
      nextOffset.current = page.length;
      setPosts(page);
      isLoading.current = false;
    });
  }, []);

  async function loadMore() {
    if (isLoading.current || !hasMore) return;
    isLoading.current = true;
    const page = await fetchPosts(nextOffset.current);
    console.log(`Loaded ${page.length} posts from ${nextOffset.current}`);
    nextOffset.current += page.length;
    setPosts((current) => [...current, ...page]);
    setHasMore(page.length > 0);
    isLoading.current = false;
  }

  function handleLike(id: string) {
    measure('Like', () => {
      setPosts((current) =>
        current.map((post) => (post.id === id ? { ...post, liked: !post.liked } : post)),
      );
    });
  }

  return (
    <View style={styles.screen}>
      <Meter />
      <FlashList
        data={posts}
        keyExtractor={(post) => post.id}
        renderItem={({ item }) => <PostRow post={item} onLike={handleLike} />}
        onEndReached={loadMore}
        // Ask for the next page when half a screen of rows is left.
        onEndReachedThreshold={0.5}
        ListFooterComponent={hasMore ? <ActivityIndicator style={styles.spinner} /> : null}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: '#f1f7f4' },
  spinner: { padding: 24 },
});
```

The first 20 posts appear after a moment. Scroll down and watch Terminal.

```text
Loaded 20 posts from 20
Loaded 20 posts from 40
```

`onEndReached` can fire again while a page is still on its way. Follow two calls. The first finds `isLoading.current` is `false`, sets it to `true`, and asks for posts from 20. The second finds `true` and returns. When the page lands, `nextOffset` becomes 40 and `isLoading` goes back to `false`.

Both are refs because they have to change immediately. A `useState` value stays the same until the next render, so the second call could still see the old one and load the same page twice.

A server has failures too, and this version doesn’t handle them. [TanStack Query](https://tanstack.com/query/latest)’s `useInfiniteQuery` keeps the pages, the loading flag, errors, and retries for you.

Like a post once more. You should still see `1 row renders`.

<aside class="note-callout" aria-label="A comment that switched the compiler off">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>Put <code>// eslint-disable-next-line react-hooks/exhaustive-deps</code> above the effect’s <code>}, []);</code> and like a post. The count goes from 1 to 13, with nothing else changed. By default, React Compiler skips a component that contains a comment silencing <code>exhaustive-deps</code> or <code>rules-of-hooks</code>, because it can’t trust that the code follows the rules it relies on. Remove the comment and the count goes back to 1.</p>
  </div>
</aside>

## Finished code

<a href="/downloads/react-native/feed.zip" download>Download the finished Feed project</a>. Unzip it, run `npm install`, then `npx expo start`.

Next, [get Sip ready to ship](/notes/react-native-ship-sip/) with tests, a release build, and a path to TestFlight.

## Try it yourself

1. **Lose a star to recycling**

   In `src/post-row.tsx`, add `const [isMarked, setIsMarked] = useState(false);` at the top of `PostRow` and import `useState`. Give the author’s `Text` an `onPress` that calls `setIsMarked(!isMarked)`, and show `{isMarked ? '★ ' : ''}` before the name. Star the first post and scroll. Which posts have a star? Now import `useRecyclingState` from `@shopify/flash-list` and use `useRecyclingState(false, [post.id])` instead. Remove the star when you’re done.

2. **Try to break the memo**

   In `renderItem`, change `onLike={handleLike}` to `onLike={(id) => handleLike(id)}`. Predict the row count, then like a post. It stays at 1, because the compiler kept one copy of your arrow. Now set `reactCompiler` to `false`, restart the server, and like again. I got 13, which is every row FlashList had on hand. Restore both.

3. **Reach the end**

   In `src/server.ts`, change `5000` to `45`. Before you scroll, write down the lines you expect in Terminal. The last one loads 0 posts, and that’s what removes the spinner. Restore `5000`.
