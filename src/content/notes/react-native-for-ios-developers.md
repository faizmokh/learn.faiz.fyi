---
title: React Native for iOS developers
description: See which of your iOS skills carry over, which habits cause bugs, and which eleven projects to build next.
tags: [React Native, iOS]
---

You already know how to ship an app. You know about signing, main-thread work, list reuse and state-driven views. Most of what’s new in React Native is the language, the rendering rules and the build tools. This page maps what you know to what you’ll use, then gives you eleven projects to practise on.

The projects use Expo SDK 58, which runs React Native 0.88 and React 19.3. You’ll need Node 22.13 or later and Xcode 26.4 or later. [Expo version table](https://docs.expo.dev/versions/v58.0.0/)

## What happens when you run an app

You write components in TypeScript. **Metro**, the development server, bundles that code and sends it to the app. A JavaScript engine called **Hermes** runs it on the device, and React Native creates real platform views from the result. A `<Text>` on iOS is drawn by native code, without a web view.

There are two kinds of change, and they reach your app differently.

| You change | What you do |
| --- | --- |
| TypeScript or styles | Save the file. Fast Refresh updates the running app. |
| Swift code | Build the app again. |
| A native package or native app setting | Regenerate the `ios` folder, then build again. |

You can start in **Expo Go**, a ready-made app that already contains a fixed set of native packages. When you want your own Swift code, you make a **development build**, which is your own app with the developer tools included. You can build it with Xcode on your Mac without an Expo account. [Expo on development builds](https://docs.expo.dev/develop/development-builds/introduction/)

If an older article talks about “the bridge”, check its date. React Native has run only on its New Architecture since version 0.82, released in October 2025. [React Native 0.82](https://reactnative.dev/blog/2025/10/08/react-native-0.82)

## Match what you know

These are starting points. Each project explains where its comparison stops working.

| On iOS | In React Native | Watch for |
| --- | --- | --- |
| `View` struct with a `body` | A function that returns JSX | The whole function runs again on each render. |
| `@State` | `useState` | You call a setter. Changing the value in place does nothing. |
| `@Binding` | A value and a callback, passed as props | Data goes down and events come back up. |
| `@Environment` | React context | Every component that reads a context renders again when its value changes. |
| `.id()` | `key` | A key only has to be unique among its siblings. |
| `VStack`, `HStack` | `View` with Flexbox | Children stack in a column by default. |
| `List`, `UITableView` | `FlatList`, FlashList | A `ScrollView` renders every row at once. |
| `NavigationStack` | Expo Router | Each screen is a file, and each file has a URL. |
| `URLSession` and `Codable` | `fetch` and TanStack Query | A 404 doesn’t throw, and TypeScript doesn’t check the JSON when it arrives. |
| `UserDefaults` | AsyncStorage | Reads are asynchronous. |
| Keychain | SecureStore | Use it for small secrets such as tokens. |
| SwiftData, Core Data | SQLite | You write the SQL and reload after a change. |
| `withAnimation`, gesture recognizers | Reanimated, Gesture Handler | Animation code can run on the UI thread, away from your React code. |
| `Info.plist`, capabilities | `app.json` and config plugins | Expo can generate the `ios` folder, so edits you make there can be lost. |
| XCTest | Jest and React Native Testing Library | Component tests run in Node, without a simulator. |

## Unlearn these habits

### Expecting state to change right away

Each render gets its own snapshot of the state. Say `count` is 0 and you run this.

```tsx
function handlePress() {
  setCount(count + 1);
  setCount(count + 1);
}
```

Both lines read the same snapshot, so both ask for `0 + 1`. You end up with 1. Pass a function when the new value depends on the old one. React gives each function the latest value, so this version reaches 2.

```tsx
setCount((current) => current + 1);
setCount((current) => current + 1);
```

[React on state as a snapshot](https://react.dev/learn/state-as-a-snapshot)

### Using an effect like `onChange`

`useEffect` looks like a mix of `onAppear` and `onChange`, so it’s tempting to put everything there. Work out values while rendering, and put the response to a tap in the tap’s handler. Save effects for keeping something outside React in step with your component, such as a subscription. [React on when to skip an effect](https://react.dev/learn/you-might-not-need-an-effect)

### Assuming both branches of an `if` are different views

In SwiftUI, the two branches of an `if` have separate identities. React looks at the component type and its position. If both branches return the same component in the same place, its state survives the switch. Give each one a different `key` when you want a fresh start. [React on preserving and resetting state](https://react.dev/learn/preserving-and-resetting-state)

### Trusting a type at runtime

`Codable` throws when the JSON doesn’t match your struct. TypeScript types are removed before the app runs. Writing `as Book[]` tells the compiler what to believe and checks nothing. Validate data from a server you don’t control.

### Testing only on iOS

The same code runs on Android, but the Back button, keyboard, shadows and permissions behave differently. Run your app there early, while the differences are still small.

## Learn just enough TypeScript

You can pick up the rest as you build. These will feel familiar.

| Swift | TypeScript |
| --- | --- |
| `let name: String` | `const name: string` |
| `String?` | `string \| undefined` |
| `user?.name ?? "Guest"` | `user?.name ?? 'Guest'` |
| `struct Drink { let ml: Int }` | `type Drink = { ml: number }` |
| `enum` with associated values | A union, such as `{ kind: 'loading' } \| { kind: 'failed'; message: string }` |
| `drinks.map { $0.ml }` | `drinks.map((drink) => drink.ml)` |

The biggest surprise is that objects and arrays are shared references, even when you declare them with `const`. React compares references to spot a change, so you make a new array with `[...drinks, drink]` and leave the old one alone.

## Build these eleven projects

Go in order through the first four, since they introduce the ideas the others use. After that, you can pick what your work needs.

1. [**Sip**](/notes/react-native-sip/), a water tracker. Components, state, Flexbox, effects and saved data.
2. [**Shelf**](/notes/react-native-shelf/), a book finder. Navigation, long lists, and loading data from an API.
3. [**Pack**](/notes/react-native-pack/), a packing list. SQLite, a swipe gesture and animation.
4. [**Lingo**](/notes/react-native-lingo/), a language detector. A development build, a Swift module and a SwiftUI chart.
5. [**Gate**](/notes/react-native-gate/), a sign-in flow. Shared state, protected screens and expired sessions.
6. [**Snap**](/notes/react-native-snap/), a photo journal. Camera, location, permissions and files.
7. [**Feed**](/notes/react-native-feed/), a 5,000-row timeline. Finding slow code and fixing it.
8. [**Ship Sip**](/notes/react-native-ship-sip/). Tests, a release build, TestFlight and over-the-air updates.
9. [**Sync**](/notes/react-native-sync/), offline notes. Queued changes, retries and conflicts.
10. [**Nudge**](/notes/react-native-nudge/), a reminder app. Notifications, deep links and background work.
11. [**Embed**](/notes/react-native-embed/). A React Native screen inside a SwiftUI app.

If your job is adding React Native to an existing iOS app, go to Embed after the first four.
