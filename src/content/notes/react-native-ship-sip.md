---
title: Test and ship a React Native app
description: Add tests and error handling to Sip, run a Release build, and follow the path to TestFlight and over-the-air updates.
tags: [Tutorial, React Native, iOS]
---

[Sip](/notes/react-native-sip/) counts the water you drink. It works on your simulator with a dev server running, which is a long way from working on somebody’s phone. You’ll add tests, catch rendering errors, give the app an identity, and run a Release build that doesn’t need your Mac. Then you’ll walk the route to TestFlight and see how a JavaScript fix can reach users without a new build.

![Sip’s error screen in a Release build. It says Something went wrong, with a Try again button below.](/images/react-native/ship-sip.png)

This is part of [React Native for iOS developers](/notes/react-native-for-ios-developers/). You’ll need Xcode 26.4 or later, Node 22.13 or later, and CocoaPods (`brew install cocoapods`).

Steps 1 to 8 are free and need no accounts. After that you need accounts:

| Part | Expo account (free plan available) | Apple Developer Program (paid) |
| --- | --- | --- |
| Steps 1–8: tests and a local Release build | No | No |
| Step 9: upload with Xcode | No | Yes |
| Step 10: upload with EAS | Yes | Yes |
| Step 11: over-the-air updates | Yes | Only to reach real iPhones through a signed build |

I ran the tests and the Release build for this tutorial. Steps 9 to 11 come from Expo’s documentation for SDK 58, and I haven’t run them. They say so again when you get there.

## Test the logic

### 1. Open Sip

Use your own Sip, or <a href="/downloads/react-native/sip.zip" download>download the finished one</a> and unzip it. In the project folder, install the packages and start the app.

```sh
npm install
npx expo start
```

Press <kbd>i</kbd>. Add a drink, check that the total changes, then press <kbd>Ctrl</kbd> + <kbd>C</kbd> to stop the server.

### 2. Test a plain function

**Jest** is the test runner, in the role XCTest plays for you. `jest-expo` teaches it about React Native. Install both, with their types.

```sh
npx expo install jest-expo jest @types/jest --dev
```

In `package.json`, add a `test` line inside `scripts`.

```json
"test": "jest"
```

Add this block at the top level of the same file, next to `scripts`.

```json
"jest": {
  "preset": "jest-expo"
},
```

Tell TypeScript about Jest’s global functions. Replace everything in `tsconfig.json`.

```json
{
  "extends": "expo/tsconfig.base",
  "compilerOptions": {
    "strict": true,
    "types": ["jest"]
  }
}
```

Create a `__tests__` folder, and add `__tests__/water-test.ts`.

```ts
import { progress, totalMl } from '../water';

test('totalMl adds up every drink', () => {
  const drinks = [
    { id: 'a', ml: 250 },
    { id: 'b', ml: 500 },
  ];

  expect(totalMl(drinks)).toBe(750);
});

test('totalMl is 0 before the first drink', () => {
  expect(totalMl([])).toBe(0);
});

test('progress stops at 1 when you pass the goal', () => {
  expect(progress(500, 2000)).toBe(0.25);
  expect(progress(2500, 2000)).toBe(1);
});
```

Run it.

```sh
npm test
```

Three tests pass. Each `test()` is a function call with a name and a closure, so there’s no class and no `test` prefix to remember. `toBe` checks for the same value, or the same object if you compare objects. For two separate objects with the same contents, use `toEqual`.

Nothing launched. These tests run in Node on your Mac, with no simulator and no host app. That makes them fast, and it also means they can’t tell you anything about real iOS behavior.

## Test the screen

### 3. Press a button in a test

**React Native Testing Library** renders components into memory and finds things the way a person using VoiceOver would.

```sh
npx expo install @testing-library/react-native --dev
```

Create `__tests__/DrinkButton-test.tsx`.

```tsx
import { render, screen, userEvent } from '@testing-library/react-native';

import { DrinkButton } from '../DrinkButton';

test('pressing the button reports its amount', async () => {
  // jest.fn() is a function that records how it was called.
  const onAdd = jest.fn();
  const user = userEvent.setup();
  await render(<DrinkButton ml={250} onAdd={onAdd} />);

  await user.press(screen.getByRole('button', { name: '+250 ml' }));

  expect(onAdd).toHaveBeenCalledWith(250);
});
```

Run `npm test` again. Four tests pass now.

`getByRole` looks for an element with the button role and that label. If you’ve written XCUITest queries, this will feel familiar, but there’s no app process here. Finding elements by role has a side effect you want: a button that this test can’t find is often one VoiceOver can’t describe.

### 4. Test the app without real storage

`useDrinks` talks to AsyncStorage, which is native code. Node has no native code, so the test needs a stand-in. The package ships one that keeps values in memory.

Create `__tests__/App-test.tsx`.

```tsx
import AsyncStorage from '@react-native-async-storage/async-storage';
import { render, screen, userEvent } from '@testing-library/react-native';

import App from '../App';

// Swap the native storage module for the in-memory version the package ships.
jest.mock('@react-native-async-storage/async-storage', () =>
  require('@react-native-async-storage/async-storage/jest/async-storage-mock')
);

beforeEach(async () => {
  await AsyncStorage.clear();
});

test('shows drinks saved by an earlier launch', async () => {
  await AsyncStorage.setItem('sip.drinks', JSON.stringify([{ id: 'a', ml: 250 }]));

  await render(<App />);

  expect(await screen.findByLabelText('Remove 250 ml')).toBeOnTheScreen();
});

test('adding a drink updates the total and saves it', async () => {
  const user = userEvent.setup();
  await render(<App />);

  await user.press(await screen.findByRole('button', { name: '+500 ml' }));

  expect(screen.getByLabelText('Remove 500 ml')).toBeOnTheScreen();
  const saved = JSON.parse((await AsyncStorage.getItem('sip.drinks')) ?? '[]');
  expect(saved).toEqual([{ id: expect.any(String), ml: 500 }]);
});

test('damaged data shows a message and is left alone', async () => {
  // useDrinks logs a warning here. Keep the test output quiet.
  jest.spyOn(console, 'warn').mockImplementation(() => {});
  await AsyncStorage.setItem('sip.drinks', 'not json');

  await render(<App />);

  expect(await screen.findByText('Could not load your drinks.')).toBeOnTheScreen();
  // Saving an empty list here would destroy data you might still recover.
  expect(await AsyncStorage.getItem('sip.drinks')).toBe('not json');
});
```

Run `npm test`. Seven tests pass.

In Swift you’d usually define a storage protocol and inject a fake. `jest.mock` works differently. It replaces the module for every file this test loads, so `useDrinks` gets the fake without knowing or changing. You trade a compile-time check for less code.

Sip shows nothing until storage has loaded. That’s why these tests use `findBy…`, which keeps retrying for a moment, where `getBy…` looks once and fails.

<aside class="note-callout" data-variant="tip" aria-label="Keep Jest running">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Tip</p>
    <p>Run <code>npm test -- --watchAll</code> while you work. Jest stays open and reruns the tests each time you save.</p>
  </div>
</aside>

These tests won’t catch a layout that’s broken on a small phone, or a native module that’s missing from the build. An end-to-end test drives the real app, like XCUITest. [Maestro](https://docs.expo.dev/eas/workflows/examples/e2e-tests/) is the option Expo documents, and its tests are short YAML files.

## Handle failure

### 5. Catch a rendering error

When a component throws while rendering, React removes the whole screen. A Release build is left with nothing to show. An **error boundary** is a component that catches errors from the components inside it and draws something else.

Create `ErrorScreen.tsx`.

```tsx
import { Component, type ErrorInfo, type ReactNode } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';

type Props = { children: ReactNode };
type State = { error: Error | null };

// React only supports error boundaries as classes, so there is no hook version.
export class ErrorScreen extends Component<Props, State> {
  state: State = { error: null };

  static getDerivedStateFromError(error: Error): State {
    return { error };
  }

  componentDidCatch(error: Error, info: ErrorInfo) {
    // A crash reporter's capture call goes here.
    console.error('Sip stopped rendering', error, info.componentStack);
  }

  render() {
    if (this.state.error === null) return this.props.children;

    return (
      <View style={styles.screen}>
        <Text style={styles.title}>Something went wrong</Text>
        <Pressable accessibilityRole="button" onPress={() => this.setState({ error: null })}>
          <Text style={styles.retry}>Try again</Text>
        </Pressable>
      </View>
    );
  }
}

const styles = StyleSheet.create({
  screen: { flex: 1, alignItems: 'center', justifyContent: 'center', gap: 16 },
  title: { fontSize: 20, fontWeight: '600', color: '#12303d' },
  retry: { padding: 12, fontSize: 17, color: '#0b6e99' },
});
```

This is the older class style of component, and error boundaries are the main reason you’ll still write one. When something inside throws, React calls `getDerivedStateFromError` to get new state, then calls `render()` again. Now `error` isn’t `null`, so the message appears.

In `App.tsx`, add the import below the `DrinkButton` one.

```tsx
import { ErrorScreen } from './ErrorScreen';
```

A boundary only catches errors from components inside it, so it has to sit above the code that might fail. Rename the existing `App` function by changing its first line.

```tsx
function SipScreen() {
```

Then add a new `App` directly above it.

```tsx
export default function App() {
  return (
    <ErrorScreen>
      <SipScreen />
    </ErrorScreen>
  );
}
```

Test it with a component that always fails. Create `__tests__/ErrorScreen-test.tsx`.

```tsx
import { render, screen } from '@testing-library/react-native';

import { ErrorScreen } from '../ErrorScreen';

function Broken(): never {
  throw new Error('Test failure');
}

test('shows a message when a child cannot render', async () => {
  // React and ErrorScreen both log the error. Keep the test output quiet.
  jest.spyOn(console, 'error').mockImplementation(() => {});

  await render(
    <ErrorScreen>
      <Broken />
    </ErrorScreen>
  );

  expect(screen.getByText('Something went wrong')).toBeOnTheScreen();
});
```

Run `npm test`. Eight tests pass.

Know what a boundary misses:

| Failure | Caught here? | What to do |
| --- | --- | --- |
| A component throws while rendering | Yes | Show a message and a way back |
| An `onPress` handler throws | No | `try`/`catch` in the handler |
| A promise rejects | No | `try`/`catch` around the `await`, as `useDrinks` does |
| Swift crashes | No | The process ends, as in any iOS app |

For real users you also want reports. [Sentry](https://docs.expo.dev/guides/using-sentry/) and [BugSnag](https://docs.expo.dev/guides/using-bugsnag/) both have Expo guides, and they cover the last three rows as well as the first. Xcode’s own crash reports still work for native crashes. For a JavaScript error, they mostly show React Native’s internals rather than your component.

## Build the real app

### 6. Give it a name and an identity

Your `Info.plist` is generated, so these settings live in `app.json`. Change or add the highlighted lines, and leave the other keys alone.

```json {3-4,10-13}
{
  "expo": {
    "name": "Sip",
    "slug": "sip",
    "version": "1.0.0",
    "orientation": "portrait",
    "icon": "./assets/icon.png",
    "ios": {
      "supportsTablet": true,
      "bundleIdentifier": "com.example.sip",
      "config": {
        "usesNonExemptEncryption": false
      }
    }
  }
}
```

| Key | What it becomes |
| --- | --- |
| `name` | The name under the icon |
| `slug` | The project’s name on Expo’s servers |
| `version` | `CFBundleShortVersionString` |
| `ios.bundleIdentifier` | The bundle ID. Use a domain you own before you upload. |
| `icon` | The app icon, from one 1024×1024 PNG with no transparency |
| `ios.config.usesNonExemptEncryption` | The export compliance answer App Store Connect asks for on each upload |

`false` tells Apple that Sip uses no encryption that needs export paperwork, which fits an app that does none of its own. Check it again for an app that does. Replace `assets/icon.png` with your own artwork when you have some. For the layered iOS 26 look, `ios.icon` also accepts an Icon Composer `.icon` file.

### 7. Run a Release build

Every build so far has loaded JavaScript from Metro. A Release build packs it inside the app. Make one for the simulator.

```sh
npx expo run:ios --configuration Release --no-bundler
```

`--no-bundler` tells Expo not to start Metro, which this build doesn’t need. The first run generates `ios/` and compiles everything, so give it several minutes. It still prints `Waiting on http://localhost:8081`, but no server is running. If iOS asks whether to open the link in “Sip”, tap **Open**.

Now prove that it stands alone. Make sure no `npx expo start` is running in any terminal. Add a drink, swipe Sip away in the app switcher, and open it again from the Home Screen. It opens, and your drink is there.

You can find the packed JavaScript too.

```sh
ls "$(xcrun simctl get_app_container booted com.example.sip)" | grep jsbundle
```

That prints `main.jsbundle`. At build time, Metro joined your files and **Hermes**, React Native’s JavaScript engine, compiled them to bytecode. If you have several simulators open, replace `booted` with the name of the one running Sip.

### 8. See the error screen for real

A development build covers errors with its own red overlay, so this is the build to check. In `App.tsx`, add this line temporarily, just above `if (status === 'loading') return null;`.

```tsx
if (total > 1000) throw new Error('Test failure');
```

Run the same Release command again. Remove any drinks you have, then tap **+500 ml** twice. At 1,000 ml Sip is fine, because the check is for more than 1,000. Tap **+500 ml** once more, and “Something went wrong” replaces the screen.

Press **Try again**. Sip comes back at 1,000 ml. The third drink is gone, and here’s why:

1. The tap sets the list to three drinks, and React calls `SipScreen` to render 1,500 ml.
2. `SipScreen` throws, so React gives up on that render and shows `ErrorScreen`’s message.
3. Effects run only after a render reaches the screen. The effect that saves drinks never ran, so storage still holds two.
4. **Try again** makes a new `SipScreen`, which loads those two drinks.

You got lucky with the order. If the drink had been saved first, every retry would load it and fail again, and so would every launch. A retry button helps with a passing problem, but bad saved data needs its own way out, such as the `failed` status in `useDrinks`.

Remove the line and build once more.

## Ship it

From here on you need accounts. I haven’t run these steps. They follow Expo’s SDK 58 documentation, and each one links to its page.

### 9. The Xcode route

**You need the paid Apple Developer Program.** You don’t need an Expo account. If you’ve shipped an iOS app before, you already know this route.

1. In [App Store Connect](https://appstoreconnect.apple.com/), create an app record with your bundle ID.
2. Run `npx expo prebuild --clean --platform ios`, then `xed ios`.
3. In **Signing & Capabilities**, choose your team. Xcode makes the certificate and profile.
4. Set the destination to **Any iOS Device**, then choose **Product**, then **Archive**.
5. In the organizer, choose **Distribute App**, then **App Store Connect**.

Archive uses the Release configuration, so the JavaScript bundle goes in for you. Your team selection lives in the generated project, so `prebuild --clean` erases it. Set `ios.appleTeamId` in `app.json` to keep it, and raise `ios.buildNumber` for each upload. [Expo’s Xcode submission guide](https://docs.expo.dev/submit/ios-manual/)

### 10. The EAS route

**You need an Expo account and the paid Apple Developer Program.** EAS is Expo’s hosted build and release service. It compiles on Expo’s machines, which helps when you want CI, or when a teammate has no Mac.

Install the command-line tool, sign in, and create the config file.

```sh
npm install --global eas-cli
eas login
eas build:configure
```

That writes `eas.json`, which holds **build profiles**. Think of a profile as a scheme and an export method in one.

```json
{
  "build": {
    "development": {
      "developmentClient": true,
      "distribution": "internal"
    },
    "preview": {
      "distribution": "internal"
    },
    "production": {}
  }
}
```

| Profile | Who it’s for | Closest Xcode idea |
| --- | --- | --- |
| `development` | You and your team, with Metro | Debug build |
| `preview` | Testers with registered devices | Release build, ad hoc export |
| `production` | TestFlight and the App Store | Archive, App Store export |

Build and upload in one go.

```sh
eas build --platform ios --profile production --auto-submit
```

EAS asks you to sign in to your Apple account. It then creates a distribution certificate and provisioning profile and keeps them on Expo’s servers. Xcode’s automatic signing does the same job but keeps the private key in your keychain. If your company won’t allow keys on a third party’s servers, use [local credentials](https://docs.expo.dev/app-signing/local-credentials/) or stay with the Xcode route.

Once Apple has processed the upload, add yourself to an internal testing group in App Store Connect and install Sip from TestFlight. Outside testers need Apple’s beta review first. Nothing goes to the App Store until you submit it for review yourself. [Build setup](https://docs.expo.dev/build/setup/) · [TestFlight](https://docs.expo.dev/submit/testflight/)

### 11. Send a fix without a new build

**You need an Expo account**, plus a build that contains the update code.

A Release build has two layers. The native layer is compiled and signed, and only a new build can change it. The JavaScript layer is a file, and the app can download a newer one. This is an **over-the-air update**, and nothing in a pure Swift app works quite like it.

```sh
npx expo install expo-updates
eas update:configure
```

The second command writes this to `app.json`, along with your project’s update URL.

```json
"runtimeVersion": {
  "policy": "appVersion"
}
```

It also gives the `preview` and `production` profiles in `eas.json` a `channel` each. Installing `expo-updates` adds native code, so make and ship a new build before you publish an update.

Two settings decide who gets an update:

- The **channel** is baked into a build. It says which stream of updates that build listens to.
- The **runtime version** says which native layer the JavaScript was written for. It must match exactly.

With the `appVersion` policy, the runtime version is your app’s `version`. Say version 1.0.0 is in the App Store and you publish an update. Only builds with runtime 1.0.0 on that channel take it. Later you add a camera library and raise `version` to 1.1.0. Updates you publish now go to 1.1.0 builds, so the old app never receives JavaScript that calls a camera it doesn’t have.

That protection depends on you. If you add native code and forget to raise the version, the old app will download code it can’t run.

Publish to your testers first.

```sh
eas update --channel preview --message "Fix the total" --environment preview
```

When it looks right, publish to everyone.

```sh
eas update --channel production --message "Fix the total" --environment production
```

By default the app checks at launch, downloads in the background, and uses the new code the next time it starts. So a user may see your fix on the second launch.

If the update is bad, roll back.

```sh
eas update:rollback
```

You choose between republishing an earlier update and going back to the JavaScript inside the build. Phones pick up a rollback the same way they pick up an update, so it isn’t instant. For a risky change, start with some of your users by adding `--rollout-percentage 10` to `eas update`. [Runtime versions](https://docs.expo.dev/eas-update/runtime-versions/) · [Rollbacks](https://docs.expo.dev/eas-update/rollbacks/) · [Rollouts](https://docs.expo.dev/eas-update/rollouts/)

<aside class="note-callout" aria-label="What Apple allows">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>Apple’s developer agreement permits downloaded interpreted code within limits. It can’t change the app’s main purpose from what you submitted, act as a store for other code, or get around iOS security. A bug fix or a copy change fits. A new product hidden behind an update doesn’t. Read section 3.3.1(B) of the <a href="https://developer.apple.com/support/terms/apple-developer-program-license-agreement/#b331">current agreement</a> before you rely on this.</p>
  </div>
</aside>

## Finished code

<a href="/downloads/react-native/ship-sip.zip" download>Download the finished project</a>. Unzip it, then run `npm install`, `npm test`, and `npx expo run:ios --configuration Release --no-bundler`. It stops at the end of step 8, because the later steps write files tied to your own accounts.

Next, [Sync](/notes/react-native-sync/) makes an app work offline and catch up when the network returns.

## Try it yourself

1. **Make a test fail.** In `water.ts`, remove `Math.min` so `progress` returns `total / goal`. Predict which test fails and what value it reports, then run `npm test`. Put `Math.min` back.
2. **Test removing a drink.** Add a test to `App-test.tsx` that saves one drink, presses **Remove 250 ml**, and expects `No drinks yet.`
3. **Lose the label.** In `DrinkButton.tsx`, delete `accessibilityRole="button"` and run the tests. Two tests fail, because they can’t find the button. Read the tree in the output, which shows what the library searched. Put the line back.
4. **Change the version.** Set `version` to `1.1.0` in `app.json`, run `npx expo prebuild --clean --platform ios`, and look for the number in `ios/Sip/Info.plist`. With the `appVersion` policy, that would also be the new runtime version. Put `1.0.0` back.
