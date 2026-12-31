---
title: Add a React Native screen to a SwiftUI app
description: Package a React Native screen as an XCFramework, open it from SwiftUI, and pass a value in and back out.
tags: [Tutorial, React Native, iOS]
---

Most React Native tutorials start with an empty app. At work you’re more likely to have a Swift app already, and want one screen in React Native. In this tutorial you’ll build **Embed**, a small SwiftUI app that shows a daily water goal. The screen that changes the goal is React Native. SwiftUI passes the current goal in, and the React Native screen sends the new one back and closes itself.

![The Embed app’s SwiftUI list, with a Daily goal row reading 2250 ml and a Change goal button.](/images/react-native/embed.png)

This is part of [React Native for iOS developers](/notes/react-native-for-ios-developers/). You should know components, props, and state, which [Sip](/notes/react-native-sip/) covers.

You’ll need Xcode 26.4 or later, Node 22.13 or later, CocoaPods (`brew install cocoapods`), and about 8 GB of free disk space. The steps use Expo SDK 58. You don’t need any accounts. You can compare your work with the [finished code](#finished-code) if you get stuck.

## Choose how the two apps meet

Expo calls an existing native app that adopts React Native a **brownfield** app, and documents two ways to do it.

| | Isolated | Integrated |
| --- | --- | --- |
| What your Swift app gets | Prebuilt XCFrameworks | React Native’s source, as pods |
| What every iOS developer installs | Nothing new | Node and CocoaPods |
| Changes to your Xcode project | Frameworks to embed | A Podfile, build phases, and build settings |
| Suits | A separate team, or a first trial | One team working on both sides daily |

You’ll use the [isolated approach](https://docs.expo.dev/brownfield/isolated-approach/). To your Swift app, the React Native screen will be one more binary dependency, like a vendor SDK. If you later want the other one, Expo has a guide for the [integrated approach](https://docs.expo.dev/brownfield/integrated-approach/).

You’ll make two projects that sit side by side:

```text
embed/
├── goal-screen/   the React Native project
└── Embed/         the SwiftUI app
```

## Build the React Native side

### 1. Create the screen’s project

Make the outer folder, then the React Native project inside it.

```sh
mkdir embed
cd embed
npx create-expo-app@latest goal-screen --template blank-typescript@sdk-58
cd goal-screen
npx expo install expo-brownfield
```

`expo-brownfield` does two jobs. It packages this project as a framework, and it carries messages between Swift and JavaScript.

Open `app.json`. The install added `"expo-brownfield"` to `plugins`. Replace the whole `plugins` array with this one.

```json
"plugins": [
  [
    "expo-brownfield",
    {
      "ios": {
        "targetName": "GoalKit",
        "bundleIdentifier": "com.example.goalkit"
      }
    }
  ]
]
```

`GoalKit` is the name you’ll `import` in Swift. A **config plugin** is code that edits the generated Xcode project. This one adds a framework target to it.

In the `ios` block of the same file, add a bundle identifier for the project itself.

```json {3}
"ios": {
  "supportsTablet": true,
  "bundleIdentifier": "com.example.goalscreen"
},
```

The framework you’re about to build is large and can be rebuilt at any time, so keep it out of Git. Add this line to the end of `.gitignore`.

```text
/artifacts
```

### 2. Write the screen

Replace everything in `App.tsx`.

```tsx
import { popToNative, sendMessage } from 'expo-brownfield';
import { useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';

type Props = {
  goal?: number;
};

// The default covers running this screen without the SwiftUI app.
export default function App({ goal = 2000 }: Props) {
  const [draft, setDraft] = useState(goal);

  function save() {
    // Swift receives this object as a [String: Any?] dictionary.
    sendMessage({ type: 'goalSaved', goal: draft });
    popToNative(true);
  }

  return (
    <View style={styles.screen}>
      <Text style={styles.title}>Daily goal</Text>
      <Text style={styles.goal}>{draft} ml</Text>

      <View style={styles.row}>
        <GoalButton label="Less" onPress={() => setDraft((ml) => Math.max(500, ml - 250))} />
        <GoalButton label="More" onPress={() => setDraft((ml) => ml + 250)} />
      </View>

      <View style={styles.row}>
        <GoalButton label="Cancel" onPress={() => popToNative(true)} />
        <GoalButton label="Save" onPress={save} />
      </View>
    </View>
  );
}

type GoalButtonProps = {
  label: string;
  onPress: () => void;
};

function GoalButton({ label, onPress }: GoalButtonProps) {
  return (
    <Pressable accessibilityRole="button" onPress={onPress} style={styles.button}>
      <Text style={styles.buttonText}>{label}</Text>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, justifyContent: 'center', gap: 16, padding: 24, backgroundColor: '#f4f9fb' },
  title: { fontSize: 20, fontWeight: '600', color: '#0b6e99' },
  goal: { fontSize: 48, fontWeight: '700', color: '#12303d' },
  row: { flexDirection: 'row', gap: 12 },
  button: { flex: 1, alignItems: 'center', padding: 14, borderRadius: 12, backgroundColor: '#0b6e99' },
  buttonText: { fontSize: 17, fontWeight: '600', color: 'white' },
});
```

`goal` will come from SwiftUI. `draft` is this screen’s own copy, like a `@State` property you set from an initializer argument. The user can change it without touching the goal in the SwiftUI app, and it only goes back when they press **Save**.

`popToNative(true)` asks the Swift side to close this screen, with animation.

### 3. Build the frameworks

From `goal-screen`, run this.

```sh
npx expo-brownfield build:ios --debug
```

It says the `ios` prebuild is missing and offers to run it. Type <kbd>y</kbd>, because pressing <kbd>Return</kbd> alone means no. The build takes a few minutes. When it finishes, look at what you have.

```sh
ls artifacts
```

You should see ten XCFrameworks. `GoalKit` holds your project. `React` is React Native, `hermesvm` is the engine that runs the JavaScript, and the others support them. Each one works on a device and in the simulator.

## Build the SwiftUI side

### 4. Create the host app

In Xcode, choose **File**, then **New**, then **Project**, and pick the iOS **App** template. Name it `Embed`, use `com.example` as the organization identifier, and choose SwiftUI. Save it in the outer `embed` folder, next to `goal-screen`.

Run it once. You should see the template’s “Hello, world!”.

### 5. Add the frameworks

1. In Finder, open `goal-screen/artifacts` and select all ten XCFrameworks.
2. Drag them into Xcode’s project navigator, onto the top-level **Embed** project.
3. In the dialog, set **Action** to **Reference files in place**, and check the **Embed** target.
4. Select the project, then the **Embed** target, then the **General** tab. Under **Frameworks, Libraries, and Embedded Content**, set all ten to **Embed & Sign**.

Referencing the files in place matters here. When you rebuild the frameworks, Xcode will use the new ones from the same folder.

Run the app again. It still says “Hello, world!”, but now it carries React Native. If it crashes at launch with `Library not loaded`, one of the ten isn’t set to **Embed & Sign**.

### 6. Open the screen from SwiftUI

Replace everything in `EmbedApp.swift`.

```swift
import GoalKit
import SwiftUI

@main
struct EmbedApp: App {
  init() {
    // Must run before the first ReactNativeView appears.
    ReactNativeHostManager.shared.initialize()
  }

  var body: some Scene {
    WindowGroup {
      ContentView()
    }
  }
}
```

Replace everything in `ContentView.swift`.

```swift
import GoalKit
import SwiftUI

struct ContentView: View {
  @State private var goal = 2000
  @State private var isEditing = false

  var body: some View {
    NavigationStack {
      List {
        LabeledContent("Daily goal", value: "\(goal) ml")
        Button("Change goal") {
          isEditing = true
        }
      }
      .navigationTitle("Embed")
    }
    .fullScreenCover(isPresented: $isEditing) {
      // "main" is the name Expo registers App.tsx under.
      ReactNativeView(moduleName: "main", initialProps: ["goal": goal])
        .ignoresSafeArea()
    }
  }
}
```

You built the debug frameworks, and a debug framework has no JavaScript inside. It asks Metro for it, so start Metro. In `goal-screen`, run this and leave it running.

```sh
npx expo start
```

Run Embed from Xcode and tap **Change goal**. The React Native screen covers the app and shows 2000 ml.

![The React Native screen, showing a daily goal of 2000 ml above Less, More, Cancel, and Save buttons.](/images/react-native/embed-screen.png)

That number came from Swift. `initialProps` is a dictionary, and its `goal` key became the `goal` prop in `App.tsx`.

Tap **More**, then **Save**. The screen closes, but the list still says 2000 ml. JavaScript sent the new goal and nobody in Swift was listening.

### 7. Listen for the answer

In `ContentView.swift`, add a third property below `isEditing`.

```swift
@State private var listenerID: String?
```

Add this modifier after the closing brace of `.fullScreenCover`.

```swift
.onAppear(perform: startListening)
```

Then add this function after `body`, inside the struct.

```swift
private func startListening() {
  guard listenerID == nil else { return }

  // @Sendable stops Swift assuming this runs on the main actor.
  listenerID = BrownfieldMessaging.addListener { @Sendable message in
    // Every JavaScript number arrives as a Double.
    guard message["type"] as? String == "goalSaved",
          let saved = message["goal"] as? Double else { return }

    // JavaScript called us, so we're on the JavaScript thread here.
    Task { @MainActor in
      goal = Int(saved)
    }
  }
}
```

Run the app. Change the goal to 2250 ml and tap **Save**. The list now says 2250 ml. Open the screen again and it starts from 2250. Tap **More**, then **Cancel**, and the list doesn’t change.

Here’s that trip from start to finish:

1. SwiftUI makes a `ReactNativeView` with `["goal": 2000]`.
2. React renders `App` with `goal` set to `2000`, and `draft` starts at `2000`.
3. **More** sets `draft` to `2250`. Swift knows nothing about it.
4. **Save** sends `{ type: 'goalSaved', goal: 2250 }`. Your closure receives a dictionary on the JavaScript thread.
5. The `Task` moves to the main actor and sets `goal`, so the list updates.
6. `popToNative` dismisses the cover.

The dictionary is where type safety stops. If JavaScript sends `target` instead of `goal`, both sides compile and the `guard` returns without a word. In a real app, keep the message names in one place on each side, and log any message you don’t recognize.

<aside class="note-callout" aria-label="Initial props are only initial">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p><code>initialProps</code> is read once, when the screen opens. Changing <code>goal</code> in SwiftUI won’t update a screen that’s already showing. To send a value to an open screen, call <code>BrownfieldMessaging.sendMessage</code> in Swift and listen with <code>addMessageListener</code> in TypeScript.</p>
  </div>
</aside>

### 8. Edit it live

With Metro and Embed both running, open the React Native screen. In `App.tsx`, change `Daily goal` to `How much water?` and save. The open screen updates by itself. You didn’t rebuild the frameworks or the Swift app. Put the text back.

You do need to run `build:ios` again when you add a library with native code, or change `app.json`.

## Leave Metro behind

### 9. Build the release version

Press <kbd>Ctrl</kbd> + <kbd>C</kbd> to stop Metro, then open the React Native screen in Embed after a fresh launch. You get a blank white screen with no explanation, because the debug framework can’t find its JavaScript. Remember what this looks like. It usually means Metro isn’t running. Stop the app in Xcode to get out of it.

Build the release frameworks.

```sh
npx expo-brownfield build:ios --release
```

This replaces the contents of `artifacts`. The JavaScript is inside the framework now, and you can see it.

```sh
find artifacts/GoalKit.xcframework -name main.jsbundle
```

That prints two paths, one for devices and one for the simulator.

In Xcode, choose **Product**, then **Scheme**, then **Edit Scheme**. Select **Run** and set **Build Configuration** to **Release**. Run the app. The React Native screen opens with no Metro running.

| | Debug frameworks | Release frameworks |
| --- | --- | --- |
| Where the JavaScript comes from | Metro, on your Mac | `main.jsbundle` inside `GoalKit` |
| Edits appear | When you save | After another `build:ios --release` |
| Errors | Full-screen report | No report. The user sees a broken or missing screen. |
| Ship it? | No | Yes |

The framework decides where the JavaScript comes from, not your Xcode scheme. A Release build of Embed that contains debug frameworks still looks for Metro. Have your CI run `build:ios --release` itself, so nobody ships the wrong ones.

To go back to development, run `npx expo-brownfield build:ios --debug` and set the scheme to **Debug**.

## Before you do this at work

**Check the size.** Your app now carries a JavaScript engine and React Native, even for one screen. Archive the app with and without the frameworks and compare the App Store size report before you decide.

**Warm it up.** `initialize()` prepares the host, but the JavaScript starts when the first screen opens. That first open is slower than later ones. Measure it on an old iPhone with release frameworks.

**Agree who owns what.** Navigation between native screens stays in Swift. Give React Native a whole screen or flow, and pass small values across the edge.

## Finished code

<a href="/downloads/react-native/embed.zip" download>Download the finished projects</a>. The frameworks aren’t included because they’re too large. In `goal-screen`, run `npm install`, then `npx expo-brownfield build:ios --debug`, then `npx expo start`. Then open `Embed/Embed.xcodeproj` and run it.

That’s the last project in the series. The [roadmap](/notes/react-native-for-ios-developers/) lists the rest if you’d like to fill in a gap.

## Try it yourself

1. **Push instead of cover.** Replace `.fullScreenCover` with a `NavigationLink` that opens `ReactNativeView`. Predict what **Save** does now, then try it. Put the cover back afterwards.
2. **Send a string.** In `App.tsx`, change `goal: draft` to `goal: String(draft)`. The screen closes, but the list keeps its old value. Work out which line in Swift stopped it, then put `goal: draft` back.
3. **Talk to an open screen.** Add a `Task` in Swift that waits three seconds after the screen opens, then calls `BrownfieldMessaging.sendMessage(["type": "hint"])`. In `App.tsx`, use `addMessageListener` inside `useEffect` to log it, and return a function that removes the listener.
4. **Package it as a Swift package.** Run `npx expo-brownfield build:ios --debug --package GoalKitPackage` and look in `artifacts`. Read `Package.swift` and compare it with dragging in ten frameworks. This empties `artifacts` first, so run the step 3 command again before you go back to Embed.
