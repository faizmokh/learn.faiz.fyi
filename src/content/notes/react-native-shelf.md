---
title: Build Shelf, a React Native book search app
description: Search Open Library with Expo Router, FlatList, typed fetch, and TanStack Query, mapped to NavigationStack, List, and Codable.
tags: [Tutorial, React Native, iOS]
---

You’ll build **Shelf**, a two-screen app that searches [Open Library](https://openlibrary.org/developers/api) and opens a page for each book. It covers what most apps spend their time on, which is navigation, long lists, and data that arrives late or not at all.

![Shelf on an iPhone simulator. A search field reads “dune” above a list of Frank Herbert books, each with a small cover, title, author, and year.](/images/react-native/shelf.png)

This is part of [React Native for iOS developers](/notes/react-native-for-ios-developers/). It assumes you know components, props, `useState`, and why state in a closure is a snapshot. If those are new, start with [Sip](/notes/react-native-sip/). You can also skip ahead to the [finished code](#finished-code).

## Set up two screens

### 1. Start from the router template

You need a Mac with Xcode 26.4 or later and an iOS simulator, and [Node.js](https://nodejs.org/) 22.13 or later. Open Library is free and needs no API key. Create the project from Expo’s default template.

```sh
npx create-expo-app@latest shelf --template default@sdk-58
cd shelf
npm run reset-project
```

The last command asks whether to move the sample files to `/example`. Answer `n` to delete them. You’re left with `src/app/index.tsx` and `src/app/_layout.tsx`.

Install the data library you’ll use in step 6, then start the app and press <kbd>i</kbd>.

```sh
npx expo install @tanstack/react-query
npx expo start
```

You should see a header that says "index" and a line of text in the middle. The project runs in Expo Go, so nothing has to be compiled in Xcode. The round blue gear on screen belongs to Expo Go.

**Expo Router** makes a screen out of every file in `src/app`. `index.tsx` is the first one, and `book/[id].tsx` will be another. A `_layout.tsx` file wraps the screens in its folder, and this one returns a `<Stack />`.

| SwiftUI | Expo Router |
| --- | --- |
| `NavigationStack { ... }` | `<Stack />` in `_layout.tsx` |
| `.navigationDestination(for:)` | A file in `src/app` |
| `NavigationLink(value:)` | `<Link href="...">` |
| `.navigationTitle("Shelf")` | `options={{ title: 'Shelf' }}` |

On iOS, the stack is a real `UINavigationController`, so you get the system header and the edge-swipe back gesture. The addressing is what’s different. In SwiftUI you push a value of any `Hashable` type. Here you go to a URL such as `/book/OL893414W`, so every screen can be reached with a deep link, and what you pass is text.

### 2. Add a search field under the header

Replace everything in `src/app/index.tsx`.

```tsx
import { useState } from 'react';
import { StyleSheet, Text, TextInput, View } from 'react-native';

export default function SearchScreen() {
  const [text, setText] = useState('');

  return (
    <View style={styles.screen}>
      <TextInput
        accessibilityLabel="Search books"
        autoCapitalize="none"
        autoCorrect={false}
        onChangeText={setText}
        placeholder="Search books"
        placeholderTextColor="#6b6257"
        returnKeyType="search"
        style={styles.input}
        value={text}
      />
      <Text style={styles.message}>Type a title and press Search.</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: '#faf7f0' },
  input: {
    margin: 16,
    padding: 14,
    borderRadius: 12,
    fontSize: 17,
    color: '#2b2620',
    backgroundColor: '#ece6d9',
  },
  message: { margin: 16, textAlign: 'center', color: '#6b6257' },
});
```

Save it. On iOS 26 or later, the field is in the wrong place. It sits behind the clock and battery icons, and the header’s title is drawn right above the message.

Expo Router gives iOS 26 the system’s transparent Liquid Glass header, and content goes under it. UIKit fixes this for you when the screen’s root is a scroll view, by adding a content inset. This screen’s root is a plain `View`, and React Native doesn’t lay it out against the safe area. So ask for a solid header on this screen. Replace `src/app/_layout.tsx`.

```tsx
import { Stack } from 'expo-router';

export default function RootLayout() {
  return (
    <Stack>
      {/* This screen's root is not a scroll view, so keep content below the header. */}
      <Stack.Screen name="index" options={{ title: 'Shelf', headerTransparent: false }} />
    </Stack>
  );
}
```

The header now says "Shelf", and the field sits below it. `<Stack.Screen>` doesn’t create a screen. The file already did that. It sets options for the route whose file name matches `name`.

`value` and `onChangeText` together are what `TextField("", text: $text)` does with a binding. React has no two-way binding, so you pass the value down and get changes back through a callback. `autoCapitalize` and `autoCorrect` stop the keyboard from rewriting what you search for.

## Show a list

### 3. Draw rows with FlatList

Create `src/books.ts`. It holds the app’s idea of a book and a helper for cover images.

```ts
export type Book = {
  id: string;
  title: string;
  author: string;
  year?: number; // Optional: some records have no date.
  coverId?: number;
};

export function coverUrl(coverId: number, size: 'M' | 'L') {
  return `https://covers.openlibrary.org/b/id/${coverId}-${size}.jpg`;
}
```

`year?: number` is close to Swift’s `year: Int?`. The missing value is `undefined`, and TypeScript makes you deal with it.

Create `src/book-row.tsx`. Files that aren’t screens belong outside `src/app`, or the router would turn them into routes. `@/` is a shortcut for `src/`, set up by the template.

```tsx
import { Image } from 'expo-image';
import { Pressable, StyleSheet, Text, View } from 'react-native';

import { coverUrl, type Book } from '@/books';

export function BookRow({ book }: { book: Book }) {
  return (
    <Pressable style={styles.row}>
      <Image
        source={book.coverId ? coverUrl(book.coverId, 'M') : undefined}
        style={styles.cover}
      />
      <View style={styles.text}>
        <Text style={styles.title} numberOfLines={2}>{book.title}</Text>
        <Text style={styles.detail}>{book.author}</Text>
        {book.year !== undefined && <Text style={styles.detail}>{book.year}</Text>}
      </View>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', gap: 14, padding: 16 },
  // Remote images have no size until they load, so set one here.
  cover: { width: 54, height: 80, borderRadius: 4, backgroundColor: '#ddd8cc' },
  text: { flex: 1, justifyContent: 'center', gap: 4 },
  title: { fontSize: 17, fontWeight: '600', color: '#2b2620' },
  detail: { fontSize: 14, color: '#6b6257' },
});
```

In `src/app/index.tsx`, add `FlatList` to the `react-native` import, then add this below that line.

```tsx

import { BookRow } from '@/book-row';
import type { Book } from '@/books';

const SAMPLE: Book[] = [
  { id: 'OL893414W', title: 'Dune', author: 'Frank Herbert', year: 1965, coverId: 11481354 },
  { id: 'OL27482W', title: 'The Hobbit', author: 'J.R.R. Tolkien', year: 1937, coverId: 14627509 },
];
```

Then replace the `<Text style={styles.message}>` line with a list.

```tsx
      <FlatList
        data={SAMPLE}
        keyboardDismissMode="on-drag"
        keyboardShouldPersistTaps="handled" // Let the first tap reach a row while typing.
        keyExtractor={(book) => book.id}
        renderItem={({ item }) => <BookRow book={item} />}
        ListEmptyComponent={<Text style={styles.message}>Type a title and press Search.</Text>}
      />
```

You should see two books with covers. A beige box holds each cover’s place until the image arrives.

`FlatList` is the everyday counterpart of `List`. `data` is the array, `keyExtractor` supplies the identity you’d get from `Identifiable`, and `renderItem` builds a row. Like `UITableView`, it only creates rows near the visible area. It doesn’t reuse cells, though. A row that scrolls far enough away is unmounted, and its state goes with it. There’s no separator, chevron, or swipe action either.

`keyboardShouldPersistTaps="handled"` fixes something `List` handles for you. By default, the first tap outside a focused field only closes the keyboard, and the row never hears about it.

## Talk to the server

### 4. Fetch with types and a status check

In `src/books.ts`, add this between the `Book` type and `coverUrl`.

```ts
type SearchResponse = {
  docs: {
    key: string;
    title: string;
    author_name?: string[];
    first_publish_year?: number;
    cover_i?: number;
  }[];
};

const API = 'https://openlibrary.org';

async function getJson<T>(url: string, signal?: AbortSignal): Promise<T> {
  const response = await fetch(url, { signal });
  // fetch only throws when there is no response at all. Check for 404 and 500 here.
  if (!response.ok) {
    throw new Error(`Open Library returned ${response.status}`);
  }
  return (await response.json()) as T; // A promise to TypeScript, not a check.
}

export async function searchBooks(term: string, signal?: AbortSignal): Promise<Book[]> {
  const fields = 'key,title,author_name,first_publish_year,cover_i';
  const url = `${API}/search.json?q=${encodeURIComponent(term)}&fields=${fields}&limit=30`;
  const data = await getJson<SearchResponse>(url, signal);

  return data.docs.map((doc) => ({
    id: doc.key.replace('/works/', ''),
    title: doc.title,
    author: doc.author_name?.[0] ?? 'Unknown author',
    year: doc.first_publish_year,
    coverId: doc.cover_i,
  }));
}
```

`async` and `await` read like Swift’s. `Promise<Book[]>` is what an `async` function returns before you await it, and `throw` doesn’t need to be declared. `<T>` is a generic, as in Swift. `signal` can cancel the request, and step 6 puts it to use.

In `src/app/index.tsx`, delete the `SAMPLE` array and replace the `books` import with this one.

```tsx
import { searchBooks, type Book } from '@/books';
```

Add this below the `text` state.

```tsx
  const [books, setBooks] = useState<Book[]>([]);

  async function search(term: string) {
    setBooks(await searchBooks(term));
  }
```

On `FlatList`, change `data={SAMPLE}` to `data={books}`. On `TextInput`, add this line after `onChangeText`.

```tsx
        onSubmitEditing={() => search(text.trim())}
```

Search for "dune". After a pause, a list of books replaces the prompt.

Two things here work differently from `URLSession` with `Codable`.

**The status check.** Like `URLSession`, `fetch` treats a 404 as a successful request. It throws only when it gets no response, such as when you’re offline. `response.ok` is `true` for 200 through 299.

**The types.** `JSONDecoder` checks every field and throws if one is missing. `as T` checks nothing, because TypeScript’s types are gone by the time the app runs. Open Library has a real example. The record for [work OL893415W](https://openlibrary.org/works/OL893415W.json) is a redirect. It arrives with status 200 and no `title`. A type that promises `title: string` still compiles, and `title` is `undefined` when you read it. For data you don’t control, a library such as [Zod](https://zod.dev/) can check it at runtime. Shelf converts the response into its own `Book` type in one place, so that’s where a check would go.

### 5. Read the submitted text from the event

The submit handler has a bug that depends on timing. It reads `text` from the render that created it. When you press Search, the submit event can arrive before React has rendered again with your last keystroke. Say you type "dune" quickly and press Search.

| Event | `text` in the latest render | What happens |
| --- | --- | --- |
| You type "dun" | `'dun'` | The field and the state agree. |
| You type "e" | `'dun'` | `setText('dune')` asks for a render that hasn’t run yet. |
| Search arrives first | `'dun'` | The handler searches for `'dun'`. |
| React renders | `'dune'` | It’s too late for that search. |

A Swift closure reading `self.text` would get the current value. This one holds a constant from an earlier call. The event carries what the native field contained when you submitted, so use that. Replace the `onSubmitEditing` line.

```tsx
        // State can be one keystroke behind here. The event has the submitted text.
        onSubmitEditing={(event) => search(event.nativeEvent.text.trim())}
```

Search again. It looks the same, but it no longer depends on winning a race.

## Handle the waiting

### 6. Let TanStack Query own the data

The search works when everything goes well. It has no spinner, no error message, and no cache. If you search for "dune" and then "emma", a slow "dune" response could arrive last and replace the right results.

[TanStack Query](https://tanstack.com/query/latest/docs/framework/react/overview) handles all of that. Replace everything in `src/app/_layout.tsx`.

```tsx
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { Stack } from 'expo-router';

// Created once, outside the component, so a re-render keeps the cache.
const queryClient = new QueryClient();

export default function RootLayout() {
  return (
    <QueryClientProvider client={queryClient}>
      <Stack>
        {/* This screen's root is not a scroll view, so keep content below the header. */}
        <Stack.Screen name="index" options={{ title: 'Shelf', headerTransparent: false }} />
      </Stack>
    </QueryClientProvider>
  );
}
```

A **provider** hands a value to every component below it, like `.environment(queryClient)`.

In `src/app/index.tsx`, add this import at the top of the file, and change the `books` import to `import { searchBooks } from '@/books';`.

```tsx
import { useQuery } from '@tanstack/react-query';
```

Replace the `books` state and the `search` function with this.

```tsx
  const [term, setTerm] = useState(''); // The last submitted search.

  const { data, isFetching, error, refetch } = useQuery({
    queryKey: ['books', term],
    queryFn: ({ signal }) => searchBooks(term, signal),
    enabled: term !== '',
    staleTime: 5 * 60 * 1000, // Reuse a result for 5 minutes before refetching.
  });
```

Change the submit handler to `onSubmitEditing={(event) => setTerm(event.nativeEvent.text.trim())}`, and change `data={books}` to `data={data}`.

Nothing reads `text` anymore, so delete the `const [text, setText]` line, and the `onChangeText` and `value` lines on `TextInput`. The native field keeps its own text, the way a `UITextField` does. Sending every keystroke through React only pays off when the screen reacts as you type.

Search for "dune", then "emma", then "dune" again. The first two take a moment. The third appears at once, from the cache.

You no longer start a request. You say which data the screen needs, and the library decides whether to fetch. The **query key** is the identity of that data. Follow the three searches:

1. `term` becomes `'dune'`. Nothing is cached under `['books', 'dune']`, so `queryFn` runs.
2. `term` becomes `'emma'`. That’s a different key with its own cache entry. If the first request were still running, the library would abort it through `signal`, which `getJson` passes to `fetch`. A late "dune" response could never land in the "emma" list.
3. `term` becomes `'dune'` again. The entry is there and less than 5 minutes old, so it’s shown without a request.

Anything `queryFn` uses that can change belongs in the key. Leave `term` out and every search would share one entry. `enabled` holds the query back until there’s something to search for.

### 7. Show loading, error, and empty

An empty list can mean four different things. You haven’t searched, the search is running, it failed, or it found nothing. In `src/app/index.tsx`, add `ActivityIndicator` and `Pressable` to the `react-native` import. Add this between the `TextInput` and the `FlatList`.

```tsx
      {isFetching && <ActivityIndicator style={styles.message} />}
      {error && !isFetching && (
        <Pressable accessibilityRole="button" onPress={() => refetch()}>
          <Text style={styles.message}>{error.message}. Tap to try again.</Text>
        </Pressable>
      )}
```

Replace the `ListEmptyComponent` line with this.

```tsx
        ListEmptyComponent={
          // While loading or after an error, the message above already explains the gap.
          isFetching || error ? undefined : (
            <Text style={styles.message}>
              {term === '' ? 'Type a title and press Search.' : 'No books found.'}
            </Text>
          )
        }
```

`a ? b : c` is the same ternary as Swift’s. Search for a new title and a spinner shows while it loads. Search for `qqzzxxyyqq` and you should see "No books found."

To see the error, change `/search.json` to `/serch.json` in `src/books.ts`, save, and search for something new. The spinner stays for several seconds because TanStack Query retries a failed request three times, waiting longer each time. Then you’ll see "Open Library returned 404. Tap to try again." Fix the spelling and save. The search may run again by itself, because Fast Refresh restarts a component’s effects. If the message is still there, tap it.

<aside class="note-callout" aria-label="Refetching on focus">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10" />
    <path d="M12 16v-4m0-4h.01" />
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>In a browser, TanStack Query refetches stale data when you return to the tab. In React Native, nothing happens when the app comes to the foreground until you connect the library to <code>AppState</code>. The <a href="https://tanstack.com/query/latest/docs/framework/react/react-native">React Native guide</a> shows how.</p>
  </div>
</aside>

## Open a book

### 8. Add a route with a parameter

In `src/books.ts`, add this type below `SearchResponse`.

```ts
type WorkResponse = {
  title: string;
  description?: string | { value: string }; // The API uses both shapes.
  covers?: number[];
};
```

Add this function above `coverUrl`.

```ts
export async function getBook(id: string, signal?: AbortSignal) {
  const data = await getJson<WorkResponse>(`${API}/works/${id}.json`, signal);
  const description =
    typeof data.description === 'string' ? data.description : data.description?.value;

  return {
    title: data.title,
    description: description ?? 'No description yet.',
    coverId: data.covers?.[0],
  };
}
```

`string | { value: string }` means the value has one shape or the other. After the `typeof` test, TypeScript knows which one it has on each side of the `:`, much like a `switch` over an enum with associated values. You’d write a custom `init(from:)` for this in Swift.

Create the folder `src/app/book`, and in it a file named `[id].tsx`, brackets included. The brackets make that part of the URL a variable.

```tsx
import { useQuery } from '@tanstack/react-query';
import { Image } from 'expo-image';
import { Stack, useLocalSearchParams } from 'expo-router';
import { ActivityIndicator, ScrollView, StyleSheet, Text } from 'react-native';

import { coverUrl, getBook } from '@/books';

export default function BookScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const { data: book, error } = useQuery({
    queryKey: ['book', id],
    queryFn: ({ signal }) => getBook(id, signal),
  });

  return (
    <ScrollView
      contentContainerStyle={styles.content}
      contentInsetAdjustmentBehavior="automatic" // Start below the transparent header.
      style={styles.screen}
    >
      <Stack.Screen options={{ title: book?.title ?? 'Book' }} />
      {error && <Text style={styles.message}>{error.message}</Text>}
      {!book && !error && <ActivityIndicator />}
      {book && (
        <>
          {book.coverId !== undefined && (
            <Image source={coverUrl(book.coverId, 'L')} style={styles.cover} contentFit="contain" />
          )}
          <Text style={styles.title}>{book.title}</Text>
          <Text style={styles.description}>{book.description}</Text>
        </>
      )}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: '#faf7f0' },
  content: { padding: 24, gap: 16 },
  cover: { height: 280 },
  title: { fontSize: 26, fontWeight: '700', color: '#2b2620' },
  description: { fontSize: 16, lineHeight: 24, color: '#2b2620' },
  message: { textAlign: 'center', color: '#6b6257' },
});
```

`<>...</>` is a **fragment**. It groups several elements without adding a view, like `Group`.

This screen’s root is a scroll view, so it can keep the transparent header. `contentInsetAdjustmentBehavior="automatic"` is the `UIScrollView` property of the same name. UIKit defaults it to automatic, but React Native defaults it to `never`, so you have to ask.

Now make the rows open it. In `src/book-row.tsx`, add this import below the `expo-image` one.

```tsx
import { Link } from 'expo-router';
```

Replace the `return` statement in `BookRow` with this. The `Pressable` is the same, wrapped in a `Link`.

```tsx
  return (
    // asChild puts the link's press handler on the Pressable, so there is no extra view.
    <Link href={{ pathname: '/book/[id]', params: { id: book.id } }} asChild>
      <Pressable style={styles.row}>
        <Image
          source={book.coverId ? coverUrl(book.coverId, 'M') : undefined}
          style={styles.cover}
        />
        <View style={styles.text}>
          <Text style={styles.title} numberOfLines={2}>{book.title}</Text>
          <Text style={styles.detail}>{book.author}</Text>
          {book.year !== undefined && <Text style={styles.detail}>{book.year}</Text>}
        </View>
      </Pressable>
    </Link>
  );
```

Search for "dune" and tap the first result. The book screen slides in with a large cover, the title in the header, and a description. Swipe from the left edge to go back. Your results are still there, because the search screen stayed mounted under this one. Open the same book again and it appears without a spinner. Its data is cached, although the library also refetches it in the background, since this query has no `staleTime`.

Follow the id through a tap. The row for Dune has `book.id` equal to `'OL893414W'`. The `Link` fills `[id]` with it and pushes `/book/OL893414W`. The router matches that to `book/[id].tsx`, and `useLocalSearchParams()` returns `{ id: 'OL893414W' }`. The screen loads the rest itself. It’s tempting to pass the whole `Book` along, but parameters travel as text in a URL, and a deep link would arrive with only the id anyway.

<aside class="note-callout note-callout--tip" aria-label="Open a screen by its URL">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
    <path d="M9 18h6m-5 4h4m-5-7c0-1-.5-1.7-1.4-2.5a6 6 0 1 1 8.8 0c-.9.8-1.4 1.5-1.4 2.5" />
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Tip</p>
    <p>You can jump straight to a book while Metro runs on its default port. In a second terminal tab, run <code>xcrun simctl openurl booted "exp://127.0.0.1:8081/--/book/OL27482W"</code>. If you have several simulators open, replace <code>booted</code> with a device id from <code>xcrun simctl list</code>.</p>
  </div>
</aside>

## Finished code

<a href="/downloads/react-native/shelf.zip" download>Download the finished Shelf project</a>. Unzip it, then run `npm install` and `npx expo start` in the folder and press <kbd>i</kbd>.

Next, [build Pack](/notes/react-native-pack/), a packing list with a SQLite database and rows you can swipe away.

## Try it yourself

1. **Break the query key**

   In `src/app/index.tsx`, change `queryKey: ['books', term]` to `queryKey: ['books']`. Search for "dune", then "emma". What does the second search show? Dune’s results stay, because both searches share one cache entry that’s still fresh. Restore `term` in the key.

2. **Open a book that doesn’t exist**

   In `src/book-row.tsx`, change `params: { id: book.id }` to `params: { id: 'OL0W' }` and tap any row. Predict whether you’ll see an error right away. The spinner stays through three retries, then the message says Open Library returned 404. Restore `book.id`.

3. **Watch a type lie**

   Use the id `'OL893415W'` in the same place. The request succeeds, but the page has no title and the header says "Book". The record is a redirect with no `title` field, and `book.title` is `undefined` even though its type is `string`. Restore `book.id`.

4. **Bring back the hidden content**

   In `src/app/book/[id].tsx`, delete the `contentInsetAdjustmentBehavior` line and open a book on iOS 26 or later. Where does the cover start? It’s now under the header. Put the line back.
