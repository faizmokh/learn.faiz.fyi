---
title: Call Swift from React Native
description: Build Lingo, a language detector with a Swift module and a SwiftUI chart inside a React Native app.
tags: [Tutorial, React Native, iOS]
---

You’ll build **Lingo**, a small app that guesses which language a sentence is written in. React Native draws the text field. Apple’s Natural Language framework makes the guess, and Swift Charts draws the result. By the end you’ll have called a Swift function from TypeScript and put a SwiftUI view inside a React Native screen.

![The finished Lingo app. The text field says Casa grande, and a bar chart below it shows Portuguese just past 50 percent, with shorter bars for Italian and Spanish.](/images/react-native/lingo.png)

This is part of [React Native for iOS developers](/notes/react-native-for-ios-developers/). You should know what a component, props, and state are. [Sip](/notes/react-native-sip/) covers all three.

You’ll need a Mac with Xcode 26.4 or later, Node 22.13 or later, and CocoaPods (`brew install cocoapods`). The steps use Expo SDK 58. You don’t need an Apple Developer account for the simulator. You can compare your work with the [finished code](#finished-code) if you get stuck.

## Leave Expo Go

### 1. Start with the JavaScript half

Create the project and start it.

```sh
npx create-expo-app@latest lingo --template blank-typescript@sdk-58
cd lingo
npx expo start
```

Replace everything in `App.tsx` with this.

```tsx
import { useState } from 'react';
import { StyleSheet, Text, TextInput, View } from 'react-native';

export default function App() {
  const [result, setResult] = useState('');

  async function detect(submitted: string) {
    setResult(submitted);
  }

  return (
    <View style={styles.screen}>
      <Text style={styles.title}>Lingo</Text>
      <TextInput
        accessibilityLabel="Text to detect"
        autoCorrect={false}
        clearButtonMode="while-editing"
        // The native field keeps the text. The event carries it when you submit.
        onSubmitEditing={(event) => detect(event.nativeEvent.text)}
        placeholder="Type a sentence"
        placeholderTextColor="#666"
        returnKeyType="done"
        style={styles.input}
      />
      <Text style={styles.result}>{result}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, paddingTop: 80, paddingHorizontal: 24, backgroundColor: 'white' },
  title: { fontSize: 28, fontWeight: '700' },
  input: { marginVertical: 24, padding: 14, borderRadius: 12, fontSize: 17, backgroundColor: '#eee' },
  result: { fontSize: 17 },
});
```

Press <kbd>i</kbd> in the terminal to open the app in the simulator. Type a sentence and press <kbd>Return</kbd>. The same sentence appears under the field. To try another, tap the field and use the clear button on its right. `detect()` is where the Swift call will go. It’s already `async`, which works like `async` in Swift: the function can `await` something without blocking the thread.

### 2. Make your own app binary

So far your code has been running in **Expo Go**, an app somebody else compiled. Expo Go downloads your JavaScript and runs it against the native code it shipped with. It has never seen your Swift, so it can’t run it.

A **development build** is your own app, compiled by Xcode on your Mac, with a small developer menu and launcher inside. Your Swift goes into that binary. Your JavaScript still arrives from **Metro**, the bundler that `npx expo start` runs.

Press <kbd>Ctrl</kbd> + <kbd>C</kbd> to stop Metro, then install the developer tools.

```sh
npx expo install expo-dev-client
```

Open `app.json` and find the `ios` block. Add a bundle identifier.

```json {3}
"ios": {
  "supportsTablet": true,
  "bundleIdentifier": "com.example.lingo"
},
```

Now compile and run it.

```sh
npx expo run:ios
```

The first build takes several minutes, because Xcode is compiling a whole app. When it finishes, iOS may ask whether to open the link in “lingo”. Tap **Open**. The app now has its own icon on the Home Screen, and the text field works as before. Later builds reuse most of that work.

This command also starts Metro, so leave it running. It prints iOS’s own logs in the same terminal. You can ignore the lines that start with `[com.apple`.

You now have an `ios/` folder with an Xcode project in it. Look in `.gitignore` and you’ll find `/ios` listed there. Expo generated the project from `app.json`, `package.json`, and a template, and it can do so again whenever you ask. Expo calls this [Continuous Native Generation](https://docs.expo.dev/workflow/continuous-native-generation/). If you’ve used XcodeGen or Tuist, it’s the same bargain: change the inputs, and never hand-edit the output.

| You want to change | Edit this |
| --- | --- |
| Bundle ID, icon, `Info.plist` keys | `app.json` |
| Native libraries | `package.json`, through `npx expo install` |
| Your own Swift | `modules/`, which you’ll create next |

<aside class="note-callout" aria-label="Why the Swift goes in modules">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>You can add a Swift file to <code>ios/</code> in Xcode and it will compile. The next <code>npx expo prebuild --clean</code> deletes the folder and your file with it. That’s why your Swift lives in <code>modules/</code>.</p>
  </div>
</aside>

## Call a Swift function

### 3. Generate a local module

Stop Metro and run this from the project folder.

```sh
npx create-expo-module@latest --local language-detector --platform apple --features AsyncFunction
```

It asks for a module name, a native module name, and an Android package name. Press <kbd>Return</kbd> each time to accept the suggestion.

A **module** here is a Swift class whose functions JavaScript can call. `--local` keeps it inside this app instead of making an npm package. These are the files that matter in `modules/language-detector/`:

| File | Job |
| --- | --- |
| `expo-module.config.json` | Names the Swift class so Expo can find it |
| `ios/LanguageDetector.podspec` | Turns the `ios` folder into a pod |
| `ios/LanguageDetectorModule.swift` | Your Swift |
| `src/LanguageDetectorModule.ts` | Tells TypeScript what the Swift offers |
| `src/LanguageDetector.types.ts` | Types shared by your TypeScript files |

You don’t add any of this to `package.json` or a Podfile. Expo scans `modules/` and links what it finds. That’s called autolinking.

### 4. Return one language

#### A. Write the Swift

Replace everything in `modules/language-detector/ios/LanguageDetectorModule.swift`.

```swift
import ExpoModulesCore
import NaturalLanguage

public class LanguageDetectorModule: Module {
  public func definition() -> ModuleDefinition {
    // JavaScript looks the module up by this name.
    Name("LanguageDetector")

    AsyncFunction("detectAsync") { (text: String) -> String? in
      let recognizer = NLLanguageRecognizer()
      recognizer.processString(text)
      return recognizer.dominantLanguage?.rawValue
    }
  }
}
```

`definition()` uses a result builder, the same Swift feature behind a SwiftUI `body`. Each line declares one thing JavaScript can see. Expo reads the closure’s types, so it converts the JavaScript string to a Swift `String` on the way in and the `String?` on the way out.

#### B. Describe it to TypeScript

TypeScript can’t read Swift. You have to repeat the signature. Replace everything in `modules/language-detector/src/LanguageDetectorModule.ts`.

```ts
import { NativeModule, requireNativeModule } from 'expo';

declare class LanguageDetectorModule extends NativeModule<{}> {
  detectAsync(text: string): Promise<string | null>;
}

// This name must match Name("LanguageDetector") in Swift.
export default requireNativeModule<LanguageDetectorModule>('LanguageDetector');
```

`declare` says “this exists somewhere else,” a bit like a header file. A `Promise` is a value that arrives later, which you unwrap with `await`. A Swift `nil` arrives as `null`.

Nothing checks this file against the Swift. If you write `Promise<number>` here, TypeScript believes you and the app still gets a string.

#### C. Call it

In `App.tsx`, add this import below the `react-native` one.

```tsx
import LanguageDetector from './modules/language-detector/src/LanguageDetectorModule';
```

Then replace `detect()`.

```tsx
async function detect(submitted: string) {
  const language = await LanguageDetector.detectAsync(submitted);
  setResult(language ?? 'No idea');
}
```

#### D. Run it, and watch it fail

Start Metro without building, and press <kbd>i</kbd>.

```sh
npx expo start
```

You get a red error: `Cannot find native module 'LanguageDetector'`. The new JavaScript reached the app, but the binary on the simulator was compiled before your Swift existed. Remember this message. It nearly always means the app needs a rebuild.

Stop Metro. The module added new native files, so regenerate the Xcode project first, then build.

```sh
npx expo prebuild --clean --platform ios
npx expo run:ios
```

If `prebuild` warns you about uncommitted changes, continue. It only deletes the generated folder.

Type `Good morning` and press <kbd>Return</kbd>. You should see `en` under the field. Then try `casa grande`, which gives `pt` for Portuguese.

### 5. Return a list of guesses

`NLLanguageRecognizer` can also say how sure it is. To send that back, you need a type that crosses between the languages.

#### A. Add a record in Swift

In `LanguageDetectorModule.swift`, add this between the imports and the class.

```swift
struct Guess: Record {
  @Field var language: String = ""
  @Field var confidence: Double = 0
}
```

A **record** is a struct that Expo can turn into a JavaScript object, much like `Codable`. Only properties marked `@Field` cross over.

Now replace the whole `AsyncFunction` with this one.

```swift
AsyncFunction("detectAsync") { (text: String) -> [Guess] in
  let recognizer = NLLanguageRecognizer()
  recognizer.processString(text)

  // The hypotheses arrive as an unordered dictionary, so sort them.
  return recognizer.languageHypotheses(withMaximum: 3)
    .sorted { $0.value > $1.value }
    .map { language, confidence in
      let guess = Guess()
      guess.language = language.rawValue
      guess.confidence = confidence
      return guess
    }
}
```

<aside class="note-callout" aria-label="Setting fields on a let constant">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p><code>let guess</code> followed by <code>guess.language = …</code> looks wrong for a struct. It compiles because <code>@Field</code> stores its value in a class behind the scenes, so setting it doesn’t change the struct itself.</p>
  </div>
</aside>

#### B. Match it in TypeScript

Replace the comment in `modules/language-detector/src/LanguageDetector.types.ts` with the same shape.

```ts
export type Guess = {
  language: string;
  confidence: number;
};
```

In `LanguageDetectorModule.ts`, add this import below the first one.

```ts
import type { Guess } from './LanguageDetector.types';
```

Then change the function’s return type.

```ts
detectAsync(text: string): Promise<Guess[]>;
```

#### C. Show the list

In `App.tsx`, add this import with the others.

```tsx
import type { Guess } from './modules/language-detector/src/LanguageDetector.types';
```

Replace the `result` state line with a list.

```tsx
const [guesses, setGuesses] = useState<Guess[]>([]);
```

Replace `detect()`.

```tsx
async function detect(submitted: string) {
  setGuesses(await LanguageDetector.detectAsync(submitted));
}
```

And replace the `<Text style={styles.result}>` line.

```tsx
{guesses.map((guess) => (
  <Text key={guess.language} style={styles.result}>
    {guess.language} {Math.round(guess.confidence * 100)}%
  </Text>
))}
```

You edited Swift, but you didn’t add or remove a native file, so you can skip `prebuild`. Press <kbd>Ctrl</kbd> + <kbd>C</kbd> to stop the last run, then build.

```sh
npx expo run:ios
```

Submit `casa grande`. You should see something close to this:

```text
pt 52%
it 19%
es 15%
```

Those two words are good Portuguese, Italian, and Spanish, so the framework hedges. Now try a full sentence, such as `Vamos a la playa`. Spanish jumps to about 99%, because there’s more to go on.

### 6. Send an error to JavaScript

Submit `12345`. No rows appear, and the user has no idea why. Let Swift say what went wrong.

In `LanguageDetectorModule.swift`, add this below the `Guess` struct.

```swift
final class LanguageNotFoundException: Exception, @unchecked Sendable {
  override var reason: String {
    "No language found in that text"
  }
}
```

Replace the `AsyncFunction` again. The highlighted lines are new.

```swift {5-9}
AsyncFunction("detectAsync") { (text: String) -> [Guess] in
  let recognizer = NLLanguageRecognizer()
  recognizer.processString(text)

  let hypotheses = recognizer.languageHypotheses(withMaximum: 3)
  // Throwing rejects the promise, so the await in JavaScript throws too.
  if hypotheses.isEmpty {
    throw LanguageNotFoundException()
  }

  // The hypotheses arrive as an unordered dictionary, so sort them.
  return hypotheses
    .sorted { $0.value > $1.value }
    .map { language, confidence in
      let guess = Guess()
      guess.language = language.rawValue
      guess.confidence = confidence
      return guess
    }
}
```

In `App.tsx`, add a second piece of state below `guesses`.

```tsx
const [problem, setProblem] = useState('');
```

Replace `detect()`.

```tsx
async function detect(submitted: string) {
  try {
    setGuesses(await LanguageDetector.detectAsync(submitted));
    setProblem('');
  } catch (error) {
    setGuesses([]);
    // JavaScript can throw any value, so check it's an error with a code first.
    const notFound =
      error instanceof Error && 'code' in error && error.code === 'ERR_LANGUAGE_NOT_FOUND';
    setProblem(notFound ? 'No language found. Try a longer sentence.' : 'Something went wrong.');
  }
}
```

Then add this line just above `{guesses.map(`.

```tsx
{problem !== '' && <Text style={styles.result}>{problem}</Text>}
```

Build with `npx expo run:ios` and submit `12345`. You should see “No language found. Try a longer sentence.”

Expo makes the `code` from your Swift class name. It drops `Exception`, puts underscores between the words, and adds `ERR_`, so `LanguageNotFoundException` becomes `ERR_LANGUAGE_NOT_FOUND`. Your `reason` crosses too, inside a longer message meant for you:

```text
Calling the 'detectAsync' function has failed
→ Caused by: No language found in that text
```

So check the `code` in your app, write your own words for the user, and keep the message for the logs.

## Put SwiftUI on the screen

### 7. Draw the chart

#### A. Write the view

Create `modules/language-detector/ios/GuessChartView.swift`.

```swift
import Charts
import ExpoModulesCore
import SwiftUI

final class GuessChartProps: ExpoSwiftUI.ViewProps {
  @Field var guesses: [Guess] = []
}

// WithHostingView wraps this in a UIHostingController so React Native can place it.
struct GuessChartView: ExpoSwiftUI.View, ExpoSwiftUI.WithHostingView {
  @ObservedObject var props: GuessChartProps

  var body: some View {
    Chart(props.guesses, id: \.language) { guess in
      BarMark(
        x: .value("Confidence", guess.confidence),
        y: .value("Language", name(for: guess.language))
      )
    }
    // Keep 100% at the right edge so bars from different sentences compare fairly.
    .chartXScale(domain: 0...1)
    .chartYAxis {
      // Language names only. The default grid lines run through them.
      AxisMarks(position: .leading) { AxisValueLabel() }
    }
  }

  private func name(for code: String) -> String {
    Locale.current.localizedString(forIdentifier: code) ?? code
  }
}
```

The body is ordinary SwiftUI. The props object is the bridge. When React passes a new `guesses` array, Expo writes it to the `@Field` and tells SwiftUI the object changed, so `body` runs again. The same `Guess` record works as a return value and as a prop.

In `LanguageDetectorModule.swift`, register the view. Put this after the closing brace of `AsyncFunction`, still inside `definition()`.

```swift
View(GuessChartView.self)
```

#### B. Wrap it in a component

Create `modules/language-detector/src/GuessChart.tsx`.

```tsx
import { requireNativeView } from 'expo';
import type { StyleProp, ViewStyle } from 'react-native';

import type { Guess } from './LanguageDetector.types';

type Props = {
  guesses: Guess[];
  style?: StyleProp<ViewStyle>;
};

// The module name first, then the name of the Swift struct.
export const GuessChart = requireNativeView<Props>('LanguageDetector', 'GuessChartView');
```

#### C. Use it

In `App.tsx`, add the import.

```tsx
import { GuessChart } from './modules/language-detector/src/GuessChart';
```

Replace the whole `{guesses.map(...)}` block with one line.

```tsx
<GuessChart guesses={guesses} style={styles.chart} />
```

Add the style after `result`.

```tsx
chart: { height: 220 },
```

React Native lays the view out, so the height comes from the style. Without one the chart gets no space, because React Native doesn’t ask this view how tall it wants to be.

You added a Swift file, so regenerate before you build. If you skip that, Xcode doesn’t know the file exists and the build fails with `cannot find 'GuessChartView' in scope`.

```sh
npx expo prebuild --clean --platform ios
npx expo run:ios
```

Submit `casa grande`, then `Good morning`. The chart redraws for each sentence, and the languages have full names now. VoiceOver can read each bar too, because Swift Charts adds that for you.

### 8. Know when to rebuild

You’ve now used every kind of change in this app. Here’s what each one needs.

| You changed | What to run |
| --- | --- |
| `.ts` or `.tsx` files | Nothing. Fast Refresh updates the running app when you save. |
| Code inside an existing Swift file | `npx expo run:ios` |
| Added or removed a Swift file, or edited `expo-module.config.json` | `npx expo prebuild --clean --platform ios`, then `npx expo run:ios` |
| `app.json`, or a library with native code | The same two commands |

To see the first row, keep Metro running and change the title from `Lingo` to `Lingo!`. Save, and the running app updates with your sentence still in the field. Put the title back.

For a longer stretch of Swift work, run `xed ios` and build from Xcode. Your files are under **Pods**, then **Development Pods**, then **LanguageDetector**. Those are the real files in `modules/`, so edits there are safe and breakpoints work.

### 9. Know which thread you’re on

Your JavaScript runs on its own thread, separate from the main thread. The `AsyncFunction` closure runs on neither. Expo puts it on a background serial queue, so slow work there won’t freeze typing or scrolling.

If a function needs UIKit, move it to the main queue by adding `.runOnQueue(.main)` after the closure. Expo also has a plain `Function`, which returns a value directly instead of a promise. JavaScript stops and waits for it, so keep those very short.

## Before you use this in a real app

**Lingo is iOS only.** You passed `--platform apple`, so there’s no Kotlin version. On Android, `requireNativeModule` throws the same `Cannot find native module` error as soon as `App.tsx` imports the file. To ship on both, add Kotlin with [`create-expo-module add-platform-support`](https://docs.expo.dev/more/create-expo-module/), or use `requireOptionalNativeModule`, which returns `null` instead of throwing, and hide the feature.

**The chart uses a type the guides barely mention.** `ExpoSwiftUI.View` is covered in Expo’s [SwiftUI extension guide](https://docs.expo.dev/versions/v58.0.0/sdk/ui/swift-ui/extending/), but `WithHostingView` is only described in the source of `expo-modules-core`. Check it when you upgrade the SDK.

**A new version of this API is coming.** [Expo Modules API 2.0](https://docs.expo.dev/modules/v2/overview/) replaces `definition()` with macros such as `@ExpoModule` and `@JS`. It’s in beta and needs SDK 59 or later. Everything here is the current API for SDK 58.

You also have other ways to reach native code:

- [Expo UI](https://docs.expo.dev/versions/v58.0.0/sdk/ui/swift-ui/) gives you ready-made SwiftUI controls from TypeScript. Look there before you write your own view.
- [Turbo Modules and Fabric](https://reactnative.dev/docs/turbo-native-modules-introduction) are React Native’s own system. Choose them when your module is mostly C++, or when it has to work in apps that don’t use Expo.

## Finished code

<a href="/downloads/react-native/lingo.zip" download>Download the finished Lingo project</a>. Unzip it, run `npm install`, then `npx expo run:ios`.

Next, [Gate](/notes/react-native-gate/) adds sign-in and keeps a session safe. If you already have a SwiftUI app and want to go the other way, [Embed](/notes/react-native-embed/) puts a React Native screen inside it.

## Try it yourself

1. **Ask for more guesses.** Change `withMaximum: 3` to `withMaximum: 6` in Swift. Predict what happens if you save the file with only Metro running, then build and check. Put the `3` back.
2. **Break the type on purpose.** In `LanguageDetector.types.ts`, rename `confidence` to `score` and run `npx tsc --noEmit`. It passes, because nothing compares that file to your Swift. Put the name back.
3. **Rename the error.** In Swift, change `LanguageNotFoundException` to `NoGuessException` in both places. Predict what the screen says when you submit `12345`, then build and check. Change the name back.
4. **Send an event back.** Add `let onSelect = EventDispatcher()` to `GuessChartProps` and call `props.onSelect([:])` from a tap gesture on the chart. Add an `onSelect` prop in `GuessChart.tsx` and log from it in `App.tsx`. Build, submit a sentence, and tap the chart. The log appears in the terminal, which is how a native view talks to React.
