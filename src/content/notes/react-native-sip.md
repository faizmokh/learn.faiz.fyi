---
title: Build Sip, your first React Native app
description: Build a water tracker with React Native and learn components, Flexbox, state, effects, and storage from an iOS developer's point of view.
tags: [Tutorial, React Native, iOS]
---

You’ll build **Sip**, a water tracker with three quick-add buttons, a progress bar, and a list of drinks that’s still there after a restart. Along the way you’ll map React’s ideas onto the SwiftUI ones you already use, and see where the two part ways.

![Sip on an iPhone simulator. The total reads 1650 ml of 2000 ml above a mostly filled blue bar, three add buttons, and a list of four drinks with Remove buttons.](/images/react-native/sip.png)

This is the first project in [React Native for iOS developers](/notes/react-native-for-ios-developers/). You can compare your work with the [finished code](#finished-code) at any point.

## Get an app on the simulator

### 1. Create the project

You need a Mac with Xcode 26.4 or later and an iOS simulator installed, [Node.js](https://nodejs.org/) 22.13 or later, and a code editor. Xcode opens TypeScript files, but an editor with TypeScript support, such as [Visual Studio Code](https://code.visualstudio.com/), will show you type errors and autocomplete as you type.

Node runs JavaScript outside a browser. It comes with `npm`, which downloads packages, and `npx`, which runs a package’s command. In Terminal, check your version, then create the project.

```sh
node --version
npx create-expo-app@latest sip --template blank-typescript@sdk-58
cd sip
npx expo start
```

[Expo](https://docs.expo.dev/) is a framework on top of React Native. It supplies the project template, the command-line tools, and a set of native modules. `@sdk-58` pins the version this tutorial was tested with. If `npm` lists vulnerabilities at the end, leave them. `npm audit fix --force` can swap in versions that don’t match the SDK.

When the terminal shows a menu of shortcuts, press <kbd>i</kbd>. Expo opens a simulator and installs an app called **Expo Go**, if it’s missing, then loads your project inside it. You should see "Open up App.tsx to start working on your app!" in the middle of a white screen. If you land on Expo Go’s developer menu instead, close it to see the app. The round blue gear on top of your app belongs to Expo Go, and opens that menu. It’s hidden in the screenshot above.

Two programs are now running.

| Piece | What it does | Closest thing you know |
| --- | --- | --- |
| **Metro**, in your terminal | Turns your TypeScript files into one JavaScript bundle and serves it to the app. | The build system, for JavaScript only |
| **Expo Go**, on the simulator | A prebuilt native app that downloads the bundle and runs it. | A host app that your code gets loaded into |

No Swift was compiled, which is why there’s no Xcode project in the folder. That works until you need native code that Expo Go doesn’t include, which [Lingo](/notes/react-native-lingo/) covers.

### 2. Draw the first screen

Open the `sip` folder in your editor. Leave Metro running, open `App.tsx`, and replace everything in it with this.

```tsx
import { StatusBar } from 'expo-status-bar';
import { StyleSheet, Text, View } from 'react-native';

export default function App() {
  return (
    <View style={styles.screen}>
      <Text style={styles.title}>Sip</Text>
      <Text style={styles.total}>0 ml</Text>
      <Text style={styles.goal}>of 2000 ml</Text>
      <StatusBar style="dark" />
    </View>
  );
}

const styles = StyleSheet.create({
  // 80 points clears the status bar and Dynamic Island on this one-screen app.
  screen: { flex: 1, paddingTop: 80, paddingHorizontal: 24, backgroundColor: '#f4f9fb' },
  title: { fontSize: 20, fontWeight: '600', color: '#0b6e99' },
  total: { marginTop: 24, fontSize: 56, fontWeight: '700', color: '#12303d' },
  goal: { fontSize: 16, color: '#4d6874' },
});
```

Save the file. The simulator changes to a pale blue screen with "Sip", a large "0 ml", and "of 2000 ml" at the top left. You didn’t rebuild or relaunch. Metro sent the changed file to the running app, which is called **Fast Refresh**.

`App` is a **component**, a function that returns a description of some UI. It plays the part of a SwiftUI `View` struct and its `body` at once. The tag syntax is **JSX**. `<Text style={styles.title}>Sip</Text>` is an expression that says "a `Text` here, with this style and this content". Curly braces drop back into JavaScript.

`View` and `Text` become native views on iOS, so this isn’t a web page. Two habits need adjusting:

- All text goes inside a `Text`. A bare string inside a `View` is an error.
- Styles are plain objects, and their order inside one object doesn’t matter. In SwiftUI, `.padding().background()` and `.background().padding()` draw different things. Here `backgroundColor` always covers the padding. Numbers are points.

Text styles also don’t flow down from a `View` the way `.font()` flows through the SwiftUI environment. Each `Text` gets its own.

<aside class="note-callout note-callout--tip" aria-label="Open the developer menu">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
    <path d="M9 18h6m-5 4h4m-5-7c0-1-.5-1.7-1.4-2.5a6 6 0 1 1 8.8 0c-.9.8-1.4 1.5-1.4 2.5" />
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Tip</p>
    <p>Press <kbd>Cmd</kbd> + <kbd>D</kbd> in the simulator, or <kbd>m</kbd> in the terminal, to open the developer menu. It has Reload and an element inspector. In the terminal, <kbd>r</kbd> reloads the app and <kbd>j</kbd> opens <a href="https://reactnative.dev/docs/react-native-devtools">React Native DevTools</a>, where your <code>console.log</code> output and breakpoints live.</p>
  </div>
</aside>

### 3. Lay out the bar and buttons with Flexbox

In `App.tsx`, add `Pressable` to the `react-native` import, so the line reads `import { Pressable, StyleSheet, Text, View } from 'react-native';`. Then add this between the "of 2000 ml" `Text` and `<StatusBar>`.

```tsx
      <View style={styles.track}>
        <View style={[styles.fill, { width: '25%' }]} />
      </View>

      <View style={styles.buttons}>
        <Pressable style={styles.button}>
          <Text style={styles.label}>+150 ml</Text>
        </Pressable>
        <Pressable style={styles.button}>
          <Text style={styles.label}>+250 ml</Text>
        </Pressable>
        <Pressable style={styles.button}>
          <Text style={styles.label}>+500 ml</Text>
        </Pressable>
      </View>
```

Add their styles inside `StyleSheet.create`, after the `goal` line.

```tsx
  track: {
    height: 14,
    marginTop: 20,
    borderRadius: 7,
    overflow: 'hidden', // Clip the square-cornered fill to the rounded track.
    backgroundColor: '#d5e6ed',
  },
  fill: { height: '100%', backgroundColor: '#0b6e99' },
  buttons: { flexDirection: 'row', gap: 10, marginTop: 24 },
  button: {
    flex: 1, // Each button takes an equal share of the row.
    alignItems: 'center',
    paddingVertical: 16,
    borderRadius: 14,
    backgroundColor: '#0b6e99',
  },
  label: { color: 'white', fontSize: 16, fontWeight: '600' },
```

You should see a bar that’s a quarter full and three equal blue buttons in a row. They don’t do anything yet.

React Native lays views out with **Flexbox**. Every `View` is already a stack, and its default direction is a column.

| You want | SwiftUI | React Native |
| --- | --- | --- |
| Top to bottom | `VStack(spacing: 10)` | `View` with `gap: 10` |
| Left to right | `HStack(spacing: 10)` | `flexDirection: 'row', gap: 10` |
| Equal widths in a row | `.frame(maxWidth: .infinity)` on each child | `flex: 1` on each child |
| Center across the stack | `alignment: .center` | `alignItems: 'center'` |
| Push items apart along the stack | `Spacer()` | `justifyContent: 'space-between'` |

The default sizing is where the analogy breaks. A `VStack` hugs its children and centers them. A column `View` stretches its children across the full width, because `alignItems` defaults to `'stretch'`. That’s why the track fills the screen without a width.

`flex: 1` is close to `fillEqually` in a `UIStackView`. On a 402-point screen, the padding takes 48 points and the two gaps take 20, leaving 334, so each button gets about 111. On `screen`, the same `flex: 1` makes the root view take the full height.

`style` accepts an array, and later entries win. That’s how the fill combines a fixed style with a width that will soon change.

## Make it count

### 4. Remember a total with useState

Add this import at the very top of `App.tsx`, above the others.

```tsx
import { useState } from 'react';
```

Add these as the first two lines inside `App`, above `return`.

```tsx
  const [total, setTotal] = useState(0);
  const percent = Math.min(total / 2000, 1) * 100; // Stop at a full bar.
```

Now use them. Change the big number to `<Text style={styles.total}>{total} ml</Text>`, and change the fill’s width from `'25%'` to a template string, JavaScript’s version of `"\(percent)%"`.

```tsx
        <View style={[styles.fill, { width: `${percent}%` }]} />
```

Last, replace the three opening `<Pressable>` tags, in order, so each has an `onPress` that matches its label.

```tsx
        <Pressable style={styles.button} onPress={() => setTotal(total + 150)}>
        <Pressable style={styles.button} onPress={() => setTotal(total + 250)}>
        <Pressable style={styles.button} onPress={() => setTotal(total + 500)}>
```

Tap **+250 ml** twice. The number goes to 250, then 500, and the bar fills to a quarter.

`useState(0)` is the counterpart of `@State private var total = 0`. It returns the current value and a function that replaces it, and the square brackets unpack the pair. `() => setTotal(total + 150)` is a closure, like `{ setTotal(total + 150) }` in Swift.

Functions whose names start with `use` are **hooks**. React matches each hook to its stored value by the order you call them, so call them at the top of a component and never inside an `if` or a loop.

Here’s the biggest difference from SwiftUI. `total` is a constant, and `setTotal` doesn’t change it. It asks React to call `App` again, and that new call gets a new constant. Follow one tap on **+250 ml**:

1. React calls `App()`. In this call, `total` is `0`. The closure for the button captures that `0`.
2. You tap. The closure runs `setTotal(0 + 250)`. In this call, `total` is still `0`.
3. React calls `App()` again. This time `useState` returns `250`, and new closures capture `250`.
4. React compares the new description with the old one and updates the native views that differ, which are the number and the bar.

So state inside a closure is a snapshot from one render. If you called `setTotal(total + 150)` twice in one handler, both calls would compute `0 + 150` and you’d end at 150. A Swift `@State` property would read the updated value and give you 300. When the next value depends on the last one, pass a function instead, as in `setTotal((current) => current + 150)`. React runs it with the latest value. You’ll use that form from here on.

`percent` doesn’t get its own state. It’s worked out from `total` on every render, like a computed property, so the two can’t disagree.

### 5. Extract a button component

The three buttons differ only in their amount. Create `DrinkButton.tsx` next to `App.tsx`.

```tsx
import { Pressable, StyleSheet, Text } from 'react-native';

type Props = {
  ml: number;
  onAdd: (ml: number) => void;
};

export function DrinkButton({ ml, onAdd }: Props) {
  return (
    <Pressable
      accessibilityRole="button"
      onPress={() => onAdd(ml)}
      style={({ pressed }) => [styles.button, pressed && styles.pressed]}
    >
      <Text style={styles.label}>+{ml} ml</Text>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  button: {
    flex: 1, // Each button takes an equal share of the row.
    alignItems: 'center',
    paddingVertical: 16,
    borderRadius: 14,
    backgroundColor: '#0b6e99',
  },
  pressed: { opacity: 0.6 },
  label: { color: 'white', fontSize: 16, fontWeight: '600' },
});
```

In `App.tsx`, add this import below the `react-native` one.

```tsx
import { DrinkButton } from './DrinkButton';
```

Add a function inside `App`, below the `percent` line.

```tsx
  function addDrink(ml: number) {
    setTotal((current) => current + ml);
  }
```

Replace the whole `<View style={styles.buttons}>` block, through its closing `</View>`, with this.

```tsx
      <View style={styles.buttons}>
        <DrinkButton ml={150} onAdd={addDrink} />
        <DrinkButton ml={250} onAdd={addDrink} />
        <DrinkButton ml={500} onAdd={addDrink} />
      </View>
```

Delete the `button` and `label` styles from `App.tsx`, and remove `Pressable` from its import. The app behaves as before, except that a button now dims while you hold it.

The values passed in JSX are **props**. They’re the counterpart of the `let` properties on a SwiftUI view. The child can’t change them, and there’s no `@Binding`. Data goes down as a value, and events come back up through a function like `onAdd`.

`Props` is a TypeScript type. `type Props = { ... }` describes the shape of an object, and `(ml: number) => void` is Swift’s `(Int) -> Void`. `{ ml, onAdd }: Props` unpacks the object in the parameter list. Try writing `ml="150"` and your editor will underline it. The types are erased before the app runs, which matters in step 9.

`pressed && styles.pressed` gives you the style when `pressed` is true and `false` otherwise. Style arrays skip `false`.

<aside class="note-callout" aria-label="Metro does not check types">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10" />
    <path d="M12 16v-4m0-4h.01" />
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>Metro strips types without checking them, so an app with type errors can still run. Your editor shows the errors, and <code>npx tsc --noEmit</code> in a second terminal tab checks the whole project. No output means it passed.</p>
  </div>
</aside>

## Keep a list of drinks

### 6. Store the drinks and derive the total

A running total can’t tell you what you drank. Create `water.ts` for the data and the math. It has no JSX, so the extension is `.ts`.

```ts
export type Drink = {
  id: string;
  ml: number;
};

export const GOAL_ML = 2000;

export function totalMl(drinks: Drink[]): number {
  return drinks.reduce((sum, drink) => sum + drink.ml, 0);
}

export function progress(total: number, goal: number): number {
  return Math.min(total / goal, 1); // Past the goal, the bar stays full.
}
```

In `App.tsx`, import them below the `DrinkButton` import.

```tsx
import { GOAL_ML, progress, totalMl, type Drink } from './water';
```

Replace the `total` state, the `percent` line, and the whole `addDrink` function with this.

```tsx
  const [drinks, setDrinks] = useState<Drink[]>([]);
  const total = totalMl(drinks);

  function addDrink(ml: number) {
    // Two drinks can share a millisecond, so add a random part.
    const drink = { id: `${Date.now()}-${Math.random()}`, ml };
    setDrinks((current) => [drink, ...current]);
  }
```

Change the goal line to `<Text style={styles.goal}>of {GOAL_ML} ml</Text>`, and the fill to use `progress`.

```tsx
        <View style={[styles.fill, { width: `${progress(total, GOAL_ML) * 100}%` }]} />
```

Then show the list. Add `ScrollView` to the `react-native` import, and put this between the buttons' closing `</View>` and `<StatusBar>`.

```tsx
      <ScrollView style={styles.list}>
        {drinks.length === 0 && <Text style={styles.empty}>No drinks yet.</Text>}
        {drinks.map((drink) => (
          <View key={drink.id} style={styles.row}>
            <Text style={styles.rowText}>{drink.ml} ml</Text>
          </View>
        ))}
      </ScrollView>
```

Add its styles after the `buttons` line.

```tsx
  list: { marginTop: 24 },
  empty: { color: '#4d6874' },
  row: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    paddingVertical: 14,
    borderBottomWidth: StyleSheet.hairlineWidth, // One physical pixel.
    borderBottomColor: '#a9c3ce',
  },
  rowText: { fontSize: 17, color: '#12303d' },
```

You’ll see "No drinks yet." Tap **+250 ml**, then **+150 ml**. The total reads 400 ml, and the list shows 150 ml above 250 ml.

`useState<Drink[]>([])` spells out the type, because an empty array on its own doesn’t say what it holds. `[drink, ...current]` builds a **new** array with the new drink in front. `...` spreads the old items into it.

A Swift array is a value, so `drinks.insert(drink, at: 0)` on a `@State` property triggers an update. A JavaScript array is a reference, closer to a class instance. React decides whether state changed by asking if it’s the same object. `drinks.unshift(drink)` would edit the array in place, React would compare it with itself, and the screen wouldn’t change. Always hand the setter a new array or object.

`drinks.map(...)` turns each drink into a row, like `ForEach`. The `key` is the `id` of an `Identifiable`. It tells React which row is which between renders.

### 7. Remove a drink

In `App.tsx`, add `Pressable` back to the `react-native` import. Add this function below `addDrink`.

```tsx
  function removeDrink(id: string) {
    setDrinks((current) => current.filter((drink) => drink.id !== id));
  }
```

Inside the row, add a button after `<Text style={styles.rowText}>{drink.ml} ml</Text>`.

```tsx
            <Pressable
              accessibilityRole="button"
              accessibilityLabel={`Remove ${drink.ml} ml`}
              hitSlop={12} // Accept taps up to 12 points outside the text.
              onPress={() => removeDrink(drink.id)}
            >
              <Text style={styles.remove}>Remove</Text>
            </Pressable>
```

Add its style after `rowText`.

```tsx
  remove: { fontSize: 15, color: '#b3261e' },
```

Add three different amounts, then remove the middle one. That row goes, the other two stay, and the total drops by the right amount. `filter` returns a new array, so it’s safe to pass to the setter.

Keys matter here. Say the list is `a, b, c` and you remove `b`. With ids as keys, React sees `a, c` and drops one row. With array positions as keys, it sees `0, 1` where it had `0, 1, 2`, so it would drop the last row and rewrite row 1 to look like `c`. If row 1 held a half-typed text field, `c` would inherit it. It’s the same identity rule as SwiftUI’s `.id()`.

## Survive a restart

### 8. Save with an effect

Press <kbd>r</kbd> in the terminal. The app reloads and your drinks are gone, because state lives in memory. You’ll save them with **AsyncStorage**, a key-value store for strings. Think of `UserDefaults` with `async` calls and no types.

Press <kbd>Ctrl</kbd> + <kbd>C</kbd> to stop Metro, then install the package and start again. `expo install` picks the version that matches your SDK.

```sh
npx expo install @react-native-async-storage/async-storage
npx expo start
```

Press <kbd>i</kbd> to reopen the app. In `App.tsx`, replace the `useState` import with these three lines, so they’re the top of the file.

```tsx
import AsyncStorage from '@react-native-async-storage/async-storage';
import { StatusBar } from 'expo-status-bar';
import { useEffect, useState } from 'react';
```

You now have `StatusBar` imported twice, so delete the older line. Below the imports, add the key.

```tsx
const STORAGE_KEY = 'sip.drinks';
```

Add this effect inside `App`, below the `const total` line.

```tsx
  useEffect(() => {
    AsyncStorage.setItem(STORAGE_KEY, JSON.stringify(drinks)).catch((error) => {
      console.warn('Could not save drinks', error);
    });
  }, [drinks]);
```

Add a drink, then press <kbd>r</kbd>. The list still comes back empty, because nothing reads the saved value yet.

A component’s body should only compute UI, since React can call it at any time. `useEffect` is where you **synchronize with something outside React**, such as storage, a timer, or a socket. The array at the end lists its **dependencies**. React runs the effect after the first render, and again after any render where one of those values changed.

It can look like `onChange(of: drinks, initial: true)`, but think of it as "which values does this outside thing need to match?" Here, storage needs to match `drinks`. If you find yourself using an effect to compute one value from another, compute it during render instead, as you did with `total`.

### 9. Load before you save

Loading has an awkward gap. The first render happens before storage answers, so `drinks` is an empty array that means "don’t know yet". Track that. Add this below the `drinks` state.

```tsx
  const [status, setStatus] = useState<'loading' | 'ready' | 'failed'>('loading');
```

`'loading' | 'ready' | 'failed'` is a **union type**. The value must be one of those three strings, much like a Swift enum without associated values.

Add the load effect above the save effect.

```tsx
  useEffect(() => {
    async function load() {
      try {
        const saved = await AsyncStorage.getItem(STORAGE_KEY);
        if (saved !== null) {
          setDrinks(JSON.parse(saved) as Drink[]);
        }
        setStatus('ready');
      } catch (error) {
        console.warn('Could not load drinks', error);
        setStatus('failed');
      }
    }
    load();
  }, []); // No dependencies, so load once.
```

Then replace the save effect with this guarded one.

```tsx
  useEffect(() => {
    // Until loading succeeds, [] means "unknown". Saving it would erase real data.
    if (status !== 'ready') return;
    AsyncStorage.setItem(STORAGE_KEY, JSON.stringify(drinks)).catch((error) => {
      console.warn('Could not save drinks', error);
    });
  }, [drinks, status]);
```

Finally, add these two lines directly above `App`'s main `return (`.

```tsx
  if (status === 'loading') return null; // Draw nothing for the moment it takes to read.
  if (status === 'failed') return <Text style={styles.failed}>Could not load your drinks.</Text>;
```

Add the last style after `remove`.

```tsx
  failed: { marginTop: 80, textAlign: 'center', color: '#4d6874' },
```

Add two drinks and press <kbd>r</kbd>. They come back. Swipe Expo Go away in the app switcher, open it again, and tap **sip** in its list of recent projects. They’re still there.

Now trace the guard. Suppose storage holds one 250 ml drink when the app starts.

| Moment | `drinks` | `status` | Save without the guard | Save with the guard |
| --- | --- | --- | --- | --- |
| First render | `[]` | `loading` | Writes `[]` over your drink | Returns early |
| Load finishes | `[250 ml]` | `ready` | Writes whatever was loaded | Writes `[250 ml]` |

Without the guard, the write and the read race in that first row. If the write wins, the load reads `[]` and the drink is gone for good. The guard also covers a failed load. `status` never becomes `ready`, so a read error can’t turn into a wipe.

`as Drink[]` isn’t a check. `JSON.parse` returns whatever was in the string, and `as` tells TypeScript to believe you. `JSONDecoder` would throw on a missing field. Here, it would surface later as an `undefined` somewhere. That’s tolerable for data only this app writes.

### 10. Move it into a custom hook

`App` now mixes storage with layout. Create `useDrinks.ts` and move the state, both effects, and both functions into it.

```ts
import AsyncStorage from '@react-native-async-storage/async-storage';
import { useEffect, useState } from 'react';

import type { Drink } from './water';

const STORAGE_KEY = 'sip.drinks';

export function useDrinks() {
  const [drinks, setDrinks] = useState<Drink[]>([]);
  const [status, setStatus] = useState<'loading' | 'ready' | 'failed'>('loading');

  useEffect(() => {
    async function load() {
      try {
        const saved = await AsyncStorage.getItem(STORAGE_KEY);
        if (saved !== null) {
          setDrinks(JSON.parse(saved) as Drink[]);
        }
        setStatus('ready');
      } catch (error) {
        console.warn('Could not load drinks', error);
        setStatus('failed');
      }
    }
    load();
  }, []); // No dependencies, so load once.

  useEffect(() => {
    // Until loading succeeds, [] means "unknown". Saving it would erase real data.
    if (status !== 'ready') return;
    AsyncStorage.setItem(STORAGE_KEY, JSON.stringify(drinks)).catch((error) => {
      console.warn('Could not save drinks', error);
    });
  }, [drinks, status]);

  function addDrink(ml: number) {
    // Two drinks can share a millisecond, so add a random part.
    const drink = { id: `${Date.now()}-${Math.random()}`, ml };
    setDrinks((current) => [drink, ...current]);
  }

  function removeDrink(id: string) {
    setDrinks((current) => current.filter((drink) => drink.id !== id));
  }

  return { drinks, status, addDrink, removeDrink };
}
```

In `App.tsx`, replace everything above `if (status === 'loading')` with this.

```tsx
import { StatusBar } from 'expo-status-bar';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';

import { DrinkButton } from './DrinkButton';
import { useDrinks } from './useDrinks';
import { GOAL_ML, progress, totalMl } from './water';

export default function App() {
  const { drinks, status, addDrink, removeDrink } = useDrinks();
  const total = totalMl(drinks);

```

Save both files. Your drinks are still listed, and adding, removing, and reloading work as before.

A custom hook is a function that calls other hooks. It fills the role you might give an `@Observable` view model, with one catch. The state belongs to the component that calls the hook, not to the hook. If two components call `useDrinks()`, each gets its own array. To share one list, call the hook in a common parent and pass the results down as props.

## Finished code

<a href="/downloads/react-native/sip.zip" download>Download the finished Sip project</a>. Unzip it, then run `npm install` and `npx expo start` in the folder and press <kbd>i</kbd>.

Next, [build Shelf](/notes/react-native-shelf/), a book search app with navigation, lists, and networking.

## Try it yourself

1. **Lose the data on purpose**

   In `useDrinks.ts`, delete the `if (status !== 'ready') return;` line and move the whole save effect above the load effect. Add a drink, then press <kbd>r</kbd>. What does the list show? The write of `[]` now reaches storage before the read does, so your drinks are gone. Put the effects back in order and restore the guard.

2. **Count from a snapshot**

   In `useDrinks.ts`, add a second `setDrinks((current) => [{ ...drink, id: drink.id + 'b' }, ...current]);` at the end of `addDrink`. One tap adds two rows. Now change both calls to use `drinks` in place of the function, as in `setDrinks([drink, ...drinks])`. Predict how many rows one tap adds. You get one, because both calls start from the same snapshot and the second replaces the first. Restore the original single line.

3. **Change the main axis**

   In `App.tsx`, change `flexDirection: 'row'` in the `buttons` style to `'column'`. Before you save, guess what `flex: 1` will do to the buttons now. The labels vanish and the list draws over the buttons. `flex: 1` now shares out height, and it also tells a button to start from zero instead of its content’s height. The container has no height to share, so only the padding is left. Restore `'row'`.

4. **Edit the array in place**

   In `addDrink`, replace the `setDrinks` line with `setDrinks((current) => { current.unshift(drink); return current; });`. Tap a button. The total and the list stay put, because React got the same array back and skipped the render. Restore the original line, which builds a new array.
