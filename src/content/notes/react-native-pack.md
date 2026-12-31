---
title: Build Pack, a swipeable packing list in React Native
description: Store a packing list in SQLite, migrate the database, and build a swipe-to-delete row that runs on the UI thread.
tags: [Tutorial, React Native, iOS]
---

You’ll build **Pack**, a packing list that keeps its items in SQLite. Tap a row to check it off, or drag it left to delete it. `List` gives you swipe actions for free. Here you’ll build one, because that’s how you learn where React Native’s threads are.

![Pack on an iPhone simulator. Under an “Add an item” field, the Rain jacket row is dragged left, showing a red Delete label behind it. Socks and Charger are checked and crossed out.](/images/react-native/pack.png)

This is part of [React Native for iOS developers](/notes/react-native-for-ios-developers/). It assumes you know `useState`, `useEffect`, and props, which [Sip](/notes/react-native-sip/) covers, and `FlatList` and routes, which [Shelf](/notes/react-native-shelf/) covers. The [finished code](#finished-code) is at the end.

## Store items in SQLite

### 1. Create the project

You need a Mac with Xcode 26.4 or later and an iOS simulator, and [Node.js](https://nodejs.org/) 22.13 or later. Create the project and clear out the sample screens. Answer `n` when the script asks about moving the files to `/example`.

```sh
npx create-expo-app@latest pack --template default@sdk-58
cd pack
npm run reset-project
npx expo install expo-sqlite expo-haptics
npx expo start
```

Press <kbd>i</kbd>. You should see a header that says "index" and one line of text. Both packages wrap native code that Expo Go already includes, so there’s still nothing to compile. The gesture and animation libraries came with the template. The round blue gear on screen belongs to Expo Go.

### 2. Open a database with a migration

Create `src/database.ts`.

```ts
import type { SQLiteDatabase } from 'expo-sqlite';

export async function migrate(db: SQLiteDatabase) {
  // Write-ahead logging lets reads continue during a write.
  await db.execAsync('PRAGMA journal_mode = WAL;');

  // SQLite stores this number in the file. A new database starts at 0.
  const row = await db.getFirstAsync<{ user_version: number }>('PRAGMA user_version');
  const version = row?.user_version ?? 0;

  if (version < 1) {
    // Both statements commit together, so a crash can't leave a half-done step.
    await db.withTransactionAsync(async () => {
      await db.execAsync(`
        CREATE TABLE items (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL
        );
        PRAGMA user_version = 1;
      `);
    });
  }
}
```

Replace everything in `src/app/_layout.tsx`.

```tsx
import { Stack } from 'expo-router';
import { SQLiteProvider } from 'expo-sqlite';

import { migrate } from '@/database';

export default function RootLayout() {
  return (
    <SQLiteProvider databaseName="pack.db" onInit={migrate}>
      <Stack>
        {/* This screen's root is not a scroll view, so keep content below the header. */}
        <Stack.Screen name="index" options={{ title: 'Pack', headerTransparent: false }} />
      </Stack>
    </SQLiteProvider>
  );
}
```

Save both files. The header changes to "Pack". If the SQL had a typo, you’d get a red error screen here instead.

`SQLiteProvider` opens `pack.db` in the app’s sandbox, waits for `migrate` to finish, and only then draws its children. Any component below it can ask for the open database. It’s close to `.modelContainer(for:)`, except that you write the SQL.

A **migration** is a step that brings an older database file up to date. SwiftData and Core Data can infer simple ones from your model. Here you number the steps yourself. On a new install, `user_version` is `0`, so step 1 runs and stores `1`. On the next launch the number is `1`, so nothing runs.

### 3. List and add items

In `src/database.ts`, add this type below the import.

```ts
export type Item = {
  id: number;
  name: string;
};
```

Add these functions at the end of the file.

```ts
export function listItems(db: SQLiteDatabase) {
  return db.getAllAsync<Item>('SELECT * FROM items ORDER BY id');
}

export function addItem(db: SQLiteDatabase, name: string) {
  return db.runAsync('INSERT INTO items (name) VALUES (?)', name);
}
```

Now replace everything in `src/app/index.tsx`.

```tsx
import { useSQLiteContext } from 'expo-sqlite';
import { useEffect, useState } from 'react';
import { FlatList, StyleSheet, Text, TextInput, View } from 'react-native';

import { addItem, listItems, type Item } from '@/database';

export default function PackScreen() {
  const db = useSQLiteContext();
  const [items, setItems] = useState<Item[]>([]);
  const [name, setName] = useState('');

  useEffect(() => {
    listItems(db).then(setItems);
  }, [db]);

  async function handleAdd(text: string) {
    const trimmed = text.trim();
    if (trimmed === '') return;
    setName(''); // Clear before the await, or it could erase what you type next.
    await addItem(db, trimmed);
    setItems(await listItems(db));
  }

  return (
    <View style={styles.screen}>
      <TextInput
        accessibilityLabel="New item"
        onChangeText={setName}
        // State can be one keystroke behind here. The event has the submitted text.
        onSubmitEditing={(event) => handleAdd(event.nativeEvent.text)}
        placeholder="Add an item"
        placeholderTextColor="#69745f"
        returnKeyType="done"
        submitBehavior="submit" // Keep the keyboard up for the next item.
        style={styles.input}
        value={name}
      />
      <FlatList
        automaticallyAdjustKeyboardInsets // iOS only: let the last rows scroll above the keyboard.
        data={items}
        keyboardShouldPersistTaps="handled" // Let the first tap reach a row while typing.
        keyExtractor={(item) => String(item.id)}
        renderItem={({ item }) => <Text style={styles.name}>{item.name}</Text>}
        ListEmptyComponent={<Text style={styles.empty}>Nothing to pack yet.</Text>}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: '#f3f5ef' },
  input: {
    margin: 16,
    padding: 14,
    borderRadius: 12,
    fontSize: 17,
    color: '#20281a', // Without this, dark mode would draw light text on white.
    backgroundColor: 'white',
  },
  name: { padding: 18, fontSize: 17, color: '#20281a' },
  empty: { margin: 16, textAlign: 'center', color: '#69745f' },
});
```

Add "Socks" and "Charger". Both appear, and the field stays ready for the next item. If you don’t see the on-screen keyboard, press <kbd>Cmd</kbd> + <kbd>K</kbd> in the simulator. It’s hidden while your Mac’s keyboard is connected. Press <kbd>r</kbd> in the terminal to reload, and they’re still listed.

The table is the source of truth, and `items` is a copy for the screen. SQLite doesn’t tell React when a row changes, and there’s no `@Query` watching the table. So each write is followed by a fresh read. When you add "Socks", `addItem` inserts row 1, `listItems` returns `[{ id: 1, name: 'Socks' }]`, and `setItems` gives React a new array to draw. The screen can’t drift from the database that way.

The `?` is a **bound parameter**. SQLite receives the statement and the value separately. Imagine building the string yourself for an item called `Bob’s hat`:

```txt
INSERT INTO items (name) VALUES ('Bob's hat')
```

The apostrophe ends the text early, and the rest is a syntax error. Worse, a carefully chosen name could run as SQL. Always pass values as parameters. `getAllAsync<Item>` is the same kind of promise as `as` in Sip. It names the shape of a row and checks nothing.

### 4. Migrate to a packed column

Items need a checked state, and you already have a database with data in it. Changing the `CREATE TABLE` in step 1 wouldn’t help, because that step has already run on your simulator, as it would have on a customer’s phone. Add a second step.

In `src/database.ts`, add this inside `migrate`, after the closing brace of `if (version < 1)`.

```ts
  if (version < 2) {
    await db.withTransactionAsync(async () => {
      await db.execAsync(`
        ALTER TABLE items ADD COLUMN packed INTEGER NOT NULL DEFAULT 0;
        PRAGMA user_version = 2;
      `);
    });
  }
```

Add the field to `Item`, after `name`.

```ts
  packed: number; // 0 or 1. SQLite has no boolean type.
```

Replace `listItems` so that packed items sink to the bottom.

```ts
export function listItems(db: SQLiteDatabase) {
  return db.getAllAsync<Item>('SELECT * FROM items ORDER BY packed, id');
}
```

Add two more functions at the end of the file.

```ts
export function toggleItem(db: SQLiteDatabase, id: number) {
  return db.runAsync('UPDATE items SET packed = 1 - packed WHERE id = ?', id);
}

export function deleteItem(db: SQLiteDatabase, id: number) {
  return db.runAsync('DELETE FROM items WHERE id = ?', id);
}
```

Save, then press <kbd>r</kbd>. "Socks" and "Charger" are still there, now with `packed` set to `0`. You may have seen an "Access to closed resource" error between the two. Saving `database.ts` gives `SQLiteProvider` a new `migrate`, so it closes the database and opens it again, and a read that was still running fails. It only happens while you edit, and reloading clears it.

Trace both kinds of install. Your simulator’s file says `1`, so the first `if` is skipped and the second runs. A new install says `0`, so both run in order and it ends with the same table. Once a migration has shipped, leave it alone and add another.

## Draw a row you can check off

### 5. Extract the row

Create `src/item-row.tsx`.

```tsx
import { Pressable, StyleSheet, Text, View } from 'react-native';

import type { Item } from '@/database';

type Props = {
  item: Item;
  onToggle: (id: number) => void;
};

export function ItemRow({ item, onToggle }: Props) {
  return (
    <View style={styles.row}>
      <Pressable
        accessibilityRole="checkbox"
        accessibilityState={{ checked: item.packed === 1 }}
        onPress={() => onToggle(item.id)}
        style={styles.press}
      >
        <View style={[styles.box, item.packed === 1 && styles.boxPacked]} />
        <Text style={[styles.name, item.packed === 1 && styles.namePacked]}>{item.name}</Text>
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  row: { backgroundColor: 'white' },
  press: { flexDirection: 'row', alignItems: 'center', gap: 14, padding: 18 },
  box: { width: 22, height: 22, borderRadius: 6, borderWidth: 2, borderColor: '#4a5d3a' },
  boxPacked: { backgroundColor: '#4a5d3a' },
  name: { flex: 1, fontSize: 17, color: '#20281a' },
  namePacked: { color: '#69745f', textDecorationLine: 'line-through' },
});
```

In `src/app/index.tsx`, add this import at the top.

```tsx
import * as Haptics from 'expo-haptics';
```

Replace the `@/database` import with these two lines.

```tsx
import { addItem, listItems, toggleItem, type Item } from '@/database';
import { ItemRow } from '@/item-row';
```

Add this function below `handleAdd`.

```tsx
  async function handleToggle(id: number) {
    Haptics.selectionAsync(); // No await: the write shouldn't wait for the tap feedback.
    await toggleItem(db, id);
    setItems(await listItems(db));
  }
```

Replace the `renderItem` line, and delete the `name` style, which has moved to the row.

```tsx
        renderItem={({ item }) => <ItemRow item={item} onToggle={handleToggle} />}
```

Tap "Socks". Its box fills, its name is crossed out, and it drops below "Charger". Tap it again and it goes back.

`Haptics.selectionAsync()` is `UISelectionFeedbackGenerator`. The simulator has no Taptic Engine, so you’ll need a real iPhone to feel it.

## Swipe to delete

### 6. Drag the row on the UI thread

Your React code runs on a **JavaScript thread**. UIKit draws on the main thread, which React Native calls the **UI thread**. If a finger moved the row through `useState`, every movement would hop to JavaScript, re-render the component, and hop back. A busy JavaScript thread would make the row lag behind the finger.

[Reanimated](https://docs.swmansion.com/react-native-reanimated/) avoids the trip. A **shared value** is a number that both threads can use, and changing it doesn’t re-render anything. A **worklet** is a small JavaScript function that runs on the UI thread. [Gesture Handler](https://docs.swmansion.com/react-native-gesture-handler/) feeds native touches to those worklets.

| | `useState` | `useSharedValue` |
| --- | --- | --- |
| Change it with | A setter | `x.set(...)` |
| A change causes | A re-render | An update to the views that use it |
| Good for | What the screen shows | Where something is right now |

Gestures need one wrapper at the root. In `src/app/_layout.tsx`, add this import below the `expo-sqlite` one.

```tsx
import { GestureHandlerRootView } from 'react-native-gesture-handler';
```

Then replace the `return` statement.

```tsx
  return (
    <GestureHandlerRootView>
      <SQLiteProvider databaseName="pack.db" onInit={migrate}>
        <Stack>
          {/* This screen's root is not a scroll view, so keep content below the header. */}
          <Stack.Screen name="index" options={{ title: 'Pack', headerTransparent: false }} />
        </Stack>
      </SQLiteProvider>
    </GestureHandlerRootView>
  );
```

In `src/item-row.tsx`, add these imports below the `react-native` one.

```tsx
import { GestureDetector, usePanGesture } from 'react-native-gesture-handler';
import Animated, { useAnimatedStyle, useSharedValue, withSpring } from 'react-native-reanimated';
```

Replace the whole `ItemRow` function.

```tsx
export function ItemRow({ item, onToggle }: Props) {
  const x = useSharedValue(0); // Horizontal offset in points. Negative is left.

  const pan = usePanGesture({
    // Start after 10 points sideways. Give up after 10 points up or down,
    // so the list can scroll.
    activeOffsetX: [-10, 10],
    failOffsetY: [-10, 10],
    onUpdate: (event) => {
      x.set(Math.min(event.translationX, 0)); // Never move right of the start.
    },
    onDeactivate: () => {
      x.set(withSpring(0));
    },
  });

  const rowStyle = useAnimatedStyle(() => ({
    transform: [{ translateX: x.get() }],
  }));

  return (
    <View style={styles.container}>
      <Text style={styles.deleteLabel}>Delete</Text>
      <GestureDetector gesture={pan}>
        <Animated.View style={[styles.row, rowStyle]}>
          <Pressable
            accessibilityRole="checkbox"
            accessibilityState={{ checked: item.packed === 1 }}
            onPress={() => onToggle(item.id)}
            style={styles.press}
          >
            <View style={[styles.box, item.packed === 1 && styles.boxPacked]} />
            <Text style={[styles.name, item.packed === 1 && styles.namePacked]}>{item.name}</Text>
          </Pressable>
        </Animated.View>
      </GestureDetector>
    </View>
  );
}
```

Add two styles at the start of `StyleSheet.create`.

```tsx
  container: { justifyContent: 'center', backgroundColor: '#b3261e' },
  // Later siblings draw on top, so the row covers this until it moves.
  deleteLabel: { position: 'absolute', right: 24, color: 'white', fontWeight: '600' },
```

Drag a row left. It follows your finger over a red background with a "Delete" label, then springs back when you let go. Drag it right and it stays put. A tap still checks it off, and a vertical drag still scrolls a long list. If the row doesn’t move at all, press <kbd>r</kbd> to start with the new root view.

`usePanGesture` is a `UIPanGestureRecognizer`, and `translationX` is what `translation(in:)` gives you. `onUpdate` runs for each movement and `onDeactivate` runs once at the end. `useAnimatedStyle` reads `x` and reruns whenever it changes. You didn’t mark any of these as worklets, because a build step does it for functions passed to these hooks. Only `Animated.View` can use an animated style. A plain `View` can’t.

<aside class="note-callout" aria-label="Get and set">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10" />
    <path d="M12 16v-4m0-4h.01" />
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>Many Reanimated examples write <code>x.value = 0</code>. The <code>get()</code> and <code>set()</code> methods do the same work. The template turns on <a href="https://react.dev/learn/react-compiler">React Compiler</a>, which expects components not to assign to properties like that, so the <a href="https://docs.swmansion.com/react-native-reanimated/docs/core/useSharedValue/">Reanimated docs</a> recommend the methods.</p>
  </div>
</aside>

### 7. Delete past a threshold

In `src/item-row.tsx`, change the `react-native` import to include `useWindowDimensions`, replace the Reanimated import, and add the worklets one.

```tsx
import { Pressable, StyleSheet, Text, useWindowDimensions, View } from 'react-native';
import { GestureDetector, usePanGesture } from 'react-native-gesture-handler';
import Animated, {
  useAnimatedStyle,
  useSharedValue,
  withSpring,
  withTiming,
} from 'react-native-reanimated';
import { scheduleOnRN } from 'react-native-worklets';
```

Replace `Props` and the first two lines of `ItemRow` with this.

```tsx
type Props = {
  item: Item;
  onToggle: (id: number) => void;
  onDelete: (id: number) => void;
};

const DELETE_DISTANCE = 120; // Points to drag before letting go deletes the row.

export function ItemRow({ item, onToggle, onDelete }: Props) {
  const { width } = useWindowDimensions();
  const x = useSharedValue(0); // Horizontal offset in points. Negative is left.
```

Replace `onDeactivate` in the gesture.

```tsx
    onDeactivate: (event) => {
      // A canceled drag, such as one cut off by an alert, should never delete.
      if (!event.canceled && x.get() < -DELETE_DISTANCE) {
        x.set(
          withTiming(-width, { duration: 180 }, (finished) => {
            // This runs on the UI thread. onDelete is a normal function, so send it back.
            if (finished) scheduleOnRN(onDelete, item.id);
          }),
        );
      } else {
        x.set(withSpring(0));
      }
    },
```

In `src/app/index.tsx`, add `deleteItem` to the `@/database` import, add this below `handleToggle`, and replace `renderItem`.

```tsx
  async function handleDelete(id: number) {
    await deleteItem(db, id);
    setItems(await listItems(db));
  }
```

```tsx
        renderItem={({ item }) => (
          <ItemRow item={item} onToggle={handleToggle} onDelete={handleDelete} />
        )}
```

Drag a row a little way and let go. It springs back. Drag it about halfway across the screen and it slides off and disappears. Reload, and it’s still gone.

Follow two drags on a screen 402 points wide.

| | Short drag | Long drag |
| --- | --- | --- |
| `x` when you let go | `-80` | `-150` |
| `x < -120`? | No | Yes |
| Animation | Spring back to `0` | Slide to `-402` in 180 ms |
| Then | Nothing | `scheduleOnRN` calls `onDelete(3)` on the JavaScript thread |
| React | Never re-renders | Deletes the row, reads the list, and renders it once |

`scheduleOnRN(onDelete, item.id)` is this library’s `DispatchQueue.main.async`, in the other direction. Pass the function and its arguments separately. Calling `onDelete(item.id)` directly in a worklet is an error, because the function lives on the other thread.

### 8. Close the gap

The rows below a deleted one jump up. Wrapping the outer view in a layout animation smooths that out. In `src/item-row.tsx`, add `LinearTransition` to the Reanimated import, above `useAnimatedStyle`.

```tsx
  LinearTransition,
```

Change the outer `<View style={styles.container}>` to this, and its closing `</View>` to `</Animated.View>`.

```tsx
    <Animated.View layout={LinearTransition} style={styles.container}>
```

Delete a row from the middle. The rows below slide up. Now tap a row to check it, and it glides to its new place. In SwiftUI you’d wrap the change in `withAnimation`. Here each row watches its own frame and animates from the old one to the new one whenever React moves it.

### 9. Offer a way without swiping

Someone using VoiceOver can’t make this drag, and nothing tells them it exists. SwiftUI has `.accessibilityAction(named:)`, and React Native has the same thing in two props. In `src/item-row.tsx`, add these to `Pressable`, above `accessibilityRole`.

```tsx
            accessibilityActions={[{ name: 'delete', label: 'Delete' }]}
            onAccessibilityAction={() => onDelete(item.id)}
```

The red "Delete" label is a problem too. It’s covered by the row, but VoiceOver would still stop on it, and it isn’t a button. Hide it by changing its opening tag.

```tsx
      <Text aria-hidden style={styles.deleteLabel}>Delete</Text>
```

Save the file. Nothing changes on screen. To try it, run the app on an iPhone with VoiceOver on, select a row, swipe up or down until you hear "Delete", and double-tap. The row goes away through the same `onDelete` as the drag. `accessibilityRole` and `accessibilityState` were there from step 5, so VoiceOver also reads the row as a checkbox and says whether it’s checked.

## Finished code

<a href="/downloads/react-native/pack.zip" download>Download the finished Pack project</a>. Unzip it, then run `npm install` and `npx expo start` in the folder and press <kbd>i</kbd>.

Next, [build Lingo](/notes/react-native-lingo/), where you’ll write your own Swift module and leave Expo Go behind.

## Try it yourself

1. **Delete with a flick**

   In `onDeactivate`, change the condition to `!event.canceled && (x.get() < -DELETE_DISTANCE || event.velocityX < -800)`. Give a row a short, fast flick. It now goes even though it moved less than 120 points, because `velocityX` is the finger’s speed in points per second. Keep it if you like it, or restore the original condition.

2. **Change the feel of the spring**

   Change `withSpring(0)` to `withSpring(0, { damping: 8, stiffness: 120 })` and let go of a short drag. Predict whether the row overshoots. Low damping makes it swing past `0`, so you’ll see red flash on the left side too. Restore `withSpring(0)`.

3. **Block JavaScript during a drag**

   At the top of `handleToggle`, add `const end = Date.now() + 2000; while (Date.now() < end) {}`. Tap one row, then right away drag another. Which part freezes? The checkbox waits two seconds, but the row still follows your finger and springs back, because the drag runs on the UI thread. Remove the line.

4. **Add a third migration**

   Add an `if (version < 3)` step that runs `ALTER TABLE items ADD COLUMN quantity INTEGER NOT NULL DEFAULT 1;` and sets `user_version` to `3`. Add `quantity: number` to `Item`, show it in the row with `{item.name} × {item.quantity}`, and reload. Your old items should all say "× 1". Your database file is now at version 3, so keep the migration even if you remove the text.
