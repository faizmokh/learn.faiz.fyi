---
title: Build a reminders app in React Native
description: Schedule local notifications, open the right screen from a tap or a link, and learn what background tasks can and can’t do.
tags: [Tutorial, React Native, iOS]
---

You’ll build **Nudge**, a small reminders app. It schedules local notifications, and tapping one opens that reminder whether the app was open, in the background, or not running at all. You’ll also open screens from links, react when someone turns notifications off, and register a background task.

![The Nudge app with a text field, buttons for 10 seconds and 1 hour, and two reminders, while a Drink water notification banner covers the top of the screen](/images/react-native/nudge.png)

This is part of the [React Native for iOS developers](/notes/react-native-for-ios-developers/) series and works on its own. If components, state, and effects are new to you, build [Sip](/notes/react-native-sip/) first.

You already know `UNUserNotificationCenter`, `onOpenURL`, and `BGTaskScheduler`. They’re still doing the work here. What’s new is where the JavaScript side has to be ready to hear from them.

You’ll need Xcode with an iOS simulator, Node 22.13 or later, and CocoaPods (`brew install cocoapods`).

## Get your own app on the simulator

### 1. Make a build with your name on it

Create the project. When `reset-project` asks about keeping the example files, answer `n`.

```bash
npx create-expo-app@latest nudge --template default@sdk-58
cd nudge
npm run reset-project
npx expo install expo-notifications expo-background-task expo-task-manager @react-native-async-storage/async-storage
```

Local notifications also work in Expo Go, but there the permission prompt, the icon, and the links belong to Expo Go. Remote push isn’t built into it at all. A custom link scheme needs an app of your own, so make one now.

In `app.json`, check that `"scheme"` is `"nudge"`, and add a bundle identifier to the existing `ios` block.

```json {3}
    "ios": {
      "icon": "./assets/expo.icon",
      "bundleIdentifier": "com.example.nudge"
    },
```

In the `plugins` list, add this entry at the end. Put a comma after the entry before it.

```json
      ["expo-notifications", { "enableRemoteNotifications": false }]
```

A **config plugin** edits the generated Xcode project for you. By default this one adds the push entitlement, which a free Apple account can’t sign. Nudge only uses local notifications, so it can do without.

Build and run it.

```bash
npx expo run:ios
```

The first build takes several minutes. It generates an `ios` folder, installs the pods, runs Xcode’s build, and starts the dev server. You should see the text from `src/app/index.tsx` in an app called nudge. From here on, saving a file updates the app, and you only need this command again after changing `app.json` or adding a native package. Otherwise start the server with `npx expo start` and open the app from its icon.

## Remind yourself of something

### 2. Save a list of reminders

Create `src/reminders.ts`.

```ts
import AsyncStorage from '@react-native-async-storage/async-storage';

export type Reminder = {
  id: string;
  title: string;
  dueAt: number; // Milliseconds since 1970, because JSON has no date type.
  done: boolean;
};

const KEY = 'reminders';

export async function loadReminders(): Promise<Reminder[]> {
  const json = await AsyncStorage.getItem(KEY);
  return json ? (JSON.parse(json) as Reminder[]) : [];
}

async function saveReminders(reminders: Reminder[]) {
  await AsyncStorage.setItem(KEY, JSON.stringify(reminders));
}

export async function addReminder(title: string, date: Date) {
  // Base 36 keeps the ID short enough to type into a link.
  const id = Date.now().toString(36);
  const reminders = await loadReminders();
  await saveReminders([...reminders, { id, title, dueAt: date.getTime(), done: false }]);
}
```

`AsyncStorage` is a key-value store for strings, a bit like `UserDefaults` with `await`. The `...reminders` part copies the old array into a new one, with the new reminder at the end.

Replace everything in `src/app/_layout.tsx`.

```tsx
import { Stack } from 'expo-router';

export default function RootLayout() {
  return (
    <Stack>
      <Stack.Screen name="index" options={{ title: 'Nudge', headerTransparent: false }} />
    </Stack>
  );
}
```

Replace everything in `src/app/index.tsx`.

```tsx
import { useFocusEffect } from 'expo-router';
import { useCallback, useRef, useState } from 'react';
import {
  Button,
  FlatList,
  StyleSheet,
  Text,
  TextInput,
  View,
  type TextInputInstance,
} from 'react-native';

import { addReminder, loadReminders, type Reminder } from '@/reminders';

export default function RemindersScreen() {
  const [reminders, setReminders] = useState<Reminder[]>([]);
  const input = useRef<TextInputInstance>(null);
  // The native field shows the text. This copy is for the buttons to read.
  const title = useRef('');

  const refresh = useCallback(async () => {
    setReminders(await loadReminders());
  }, []);

  // Runs when this screen appears, including when you come back to it.
  useFocusEffect(
    useCallback(() => {
      refresh();
    }, [refresh])
  );

  async function handleAdd(seconds: number) {
    const trimmed = title.current.trim();
    if (trimmed === '') return;
    title.current = '';
    input.current?.clear();
    await addReminder(trimmed, new Date(Date.now() + seconds * 1000));
    await refresh();
  }

  return (
    <View style={styles.screen}>
      <TextInput
        accessibilityLabel="Reminder"
        onChangeText={(text) => {
          title.current = text;
        }}
        placeholder="Remind me to…"
        placeholderTextColor="#75657d"
        ref={input}
        style={styles.input}
      />
      <View style={styles.buttons}>
        <Button title="In 10 seconds" onPress={() => handleAdd(10)} />
        <Button title="In 1 hour" onPress={() => handleAdd(60 * 60)} />
      </View>
      <FlatList
        data={reminders}
        keyboardShouldPersistTaps="handled"
        keyExtractor={(item) => item.id}
        renderItem={({ item }) => (
          <View style={styles.row}>
            <Text style={[styles.title, item.done && styles.done]}>{item.title}</Text>
            <Text style={styles.time}>{new Date(item.dueAt).toLocaleTimeString()}</Text>
          </View>
        )}
        ListEmptyComponent={<Text style={styles.empty}>Nothing to remember.</Text>}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, paddingBottom: 32, backgroundColor: '#f7f3f9' },
  input: {
    margin: 16,
    padding: 14,
    borderRadius: 12,
    fontSize: 17,
    color: '#2a1f30',
    backgroundColor: 'white',
  },
  buttons: { flexDirection: 'row', justifyContent: 'space-evenly', marginBottom: 16 },
  warning: { marginHorizontal: 16, marginBottom: 16, padding: 12, backgroundColor: '#fdeccf' },
  warningText: { textAlign: 'center', color: '#5c3d00' },
  row: {
    flexDirection: 'row',
    gap: 12,
    padding: 18,
    borderBottomWidth: 1,
    borderBottomColor: '#ece4f0',
    backgroundColor: 'white',
  },
  title: { flex: 1, fontSize: 17, color: '#2a1f30' },
  done: { color: '#75657d', textDecorationLine: 'line-through' },
  time: { fontSize: 15, color: '#75657d' },
  empty: { margin: 16, textAlign: 'center', color: '#75657d' },
});
```

Type `Stretch` and tap **In 1 hour**. The reminder appears with its time. Reload with <kbd>r</kbd> in the Expo terminal and it’s still there. It won’t remind you of anything yet.

`useFocusEffect` is the closest thing to `.onAppear` here. It runs each time the screen comes to the front of the stack. `useCallback` gives React the same function object on every render. Without it, the effect would see a “new” function each time and run again after every state change.

`useRef` gives you a box that survives renders, and changing its `current` doesn’t cause one. Nothing on screen depends on the half-typed title, so it doesn’t need to be state. The `input` ref holds the native text field, which is how `handleAdd` can clear it.

### 3. Ask, then schedule

In `src/reminders.ts`, import the library below the first import.

```ts
import * as Notifications from 'expo-notifications';
```

At the end of `addReminder`, after `saveReminders`, schedule the notification.

```ts

  await Notifications.scheduleNotificationAsync({
    // Reusing the reminder's ID means there's no second ID to store.
    identifier: id,
    content: { title, body: 'Tap to open', sound: 'default', data: { url: `/reminder/${id}` } },
    trigger: { type: Notifications.SchedulableTriggerInputTypes.DATE, date },
  });
```

This maps onto what you know. `identifier` is the request identifier, `data` is `userInfo`, and the trigger becomes a `UNNotificationTrigger`. iOS holds on to the request, so it’s delivered even if the app is killed. Its limit of 64 pending requests per app still applies too.

In `src/app/index.tsx`, import the library at the top.

```tsx
import * as Notifications from 'expo-notifications';
```

In `handleAdd`, ask for permission just above `await addReminder`.

```tsx
    await Notifications.requestPermissionsAsync();
```

iOS shows the prompt once. After that, the call returns the earlier answer without asking. Asking here, when someone has just made a reminder, gives the prompt a reason that they can see. The reminder is saved whatever they pick.

Type `Drink water`, tap **In 10 seconds**, and allow notifications. Go to the Home Screen right away. A banner arrives about ten seconds later. Tapping it opens the app on the list, because nothing reads `data.url` yet.

### 4. Decide what happens in the foreground

Until you say otherwise, `expo-notifications` shows the banner and plays the sound even with your app in front. Set the rule yourself. In `src/app/_layout.tsx`, add this import at the top.

```tsx
import * as Notifications from 'expo-notifications';
```

Then add the handler above `RootLayout`.

```tsx
Notifications.setNotificationHandler({
  handleNotification: async () => ({
    shouldShowBanner: true,
    shouldShowList: true,
    shouldPlaySound: false, // You're already looking at the app.
    shouldSetBadge: false,
  }),
});
```

This is `userNotificationCenter(_:willPresent:)`, and the four fields are the presentation options. It sits outside the component so it runs once, when the file loads, rather than on every render. You have three seconds to answer, or the library shows the notification anyway.

Add another 10-second reminder and stay in the app. The banner drops down over your list, without the sound.

## Open the right screen

### 5. Give each reminder a screen

Add this at the end of `src/reminders.ts`.

```ts
export async function finishReminder(id: string) {
  const reminders = await loadReminders();
  await saveReminders(reminders.map((item) => (item.id === id ? { ...item, done: true } : item)));

  await Notifications.cancelScheduledNotificationAsync(id); // Not delivered yet.
  await Notifications.dismissNotificationAsync(id); // Already in Notification Center.
}
```

A notification is in one of two places, just as in UIKit, so there are two calls. Each does nothing if the ID isn’t there.

Create `src/app/reminder/[id].tsx`. The file path is the route, and the brackets make `id` a parameter. So `/reminder/abc` opens this screen with `id` set to `abc`.

```tsx
import * as Linking from 'expo-linking';
import { useLocalSearchParams, useRouter } from 'expo-router';
import { useEffect, useState } from 'react';
import { Button, StyleSheet, Text, View } from 'react-native';

import { finishReminder, loadReminders, type Reminder } from '@/reminders';

export default function ReminderScreen() {
  const router = useRouter();
  const { id } = useLocalSearchParams<{ id: string }>();
  // undefined means still loading. null means there's no such reminder.
  const [reminder, setReminder] = useState<Reminder | null>();

  useEffect(() => {
    async function load() {
      const reminders = await loadReminders();
      setReminder(reminders.find((item) => item.id === id) ?? null);
    }
    load();
  }, [id]);

  async function handleDone() {
    await finishReminder(id);
    router.back();
  }

  if (reminder === undefined) return null;
  if (reminder === null) return <Text style={styles.detail}>This reminder doesn’t exist.</Text>;

  return (
    <View style={styles.screen}>
      <Text style={styles.title}>{reminder.title}</Text>
      <Text style={styles.detail}>{new Date(reminder.dueAt).toLocaleString()}</Text>
      <Text selectable style={styles.detail}>
        {Linking.createURL(`/reminder/${id}`)}
      </Text>
      {!reminder.done && <Button title="Mark as done" onPress={handleDone} />}
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, gap: 16, padding: 24, backgroundColor: '#f7f3f9' },
  title: { fontSize: 28, fontWeight: '700', color: '#2a1f30' },
  detail: { padding: 4, fontSize: 16, color: '#75657d' },
});
```

In `src/app/_layout.tsx`, add the screen below the `index` one.

```tsx
      <Stack.Screen
        name="reminder/[id]"
        options={{ title: 'Reminder', headerTransparent: false }}
      />
```

In `src/app/index.tsx`, add `Link` to the `expo-router` import and `Pressable` to the `react-native` import. Then replace `renderItem`.

```tsx
        renderItem={({ item }) => (
          <Link href={{ pathname: '/reminder/[id]', params: { id: item.id } }} asChild>
            <Pressable style={styles.row}>
              <Text style={[styles.title, item.done && styles.done]}>{item.title}</Text>
              <Text style={styles.time}>{new Date(item.dueAt).toLocaleTimeString()}</Text>
            </Pressable>
          </Link>
        )}
```

Add a 10-second reminder, open it at once, and tap **Mark as done**. You land back on the list with the title crossed out, and no notification arrives.

### 6. Follow a tapped notification

In `src/app/_layout.tsx`, change the `expo-router` import and add `useEffect`.

```tsx
import { Stack, useRouter, type Href } from 'expo-router';
import { useEffect } from 'react';
```

Add this at the top of `RootLayout`, above `return`.

```tsx
  const router = useRouter();
  const response = Notifications.useLastNotificationResponse();

  useEffect(() => {
    const url = response?.notification.request.content.data?.url;
    if (typeof url !== 'string') return;
    // Forget the tap, or the next one with the same identifier would be ignored.
    Notifications.clearLastNotificationResponse();
    router.push(url as Href);
  }, [response, router]);
```

In UIKit you’d get `didReceive response` as a callback. Here the latest tap is a value. When it changes, React renders the layout again, and the effect pushes the route. `response?.` works like Swift’s optional chaining. The `typeof` check is needed because `data` can hold anything. `as Href` is a cast: Expo Router generates a type for the routes you have, and TypeScript can’t check a string that arrives at runtime against it.

Try all three cases. Use a new 10-second reminder for each.

1. **Foreground.** Stay on the list and tap the banner when it drops down.
2. **Background.** Go to the Home Screen, then tap the banner.
3. **Not running.** Open the app switcher, swipe Nudge away, and tap the banner when it arrives.

Each one ends on the right reminder, with the list behind it.

The third case is the one that catches people out. Look at the order of a cold start:

| Order | What happens | Who knows about the tap |
| --- | --- | --- |
| 1 | You tap, and iOS launches the app | iOS |
| 2 | Native code starts and receives the response | the native module, which stores it |
| 3 | The JavaScript bundle loads and runs | still only the native module |
| 4 | `RootLayout` renders and calls the hook | the hook reads the stored response |
| 5 | The effect runs | `router.push('/reminder/…')` |

At step 2 there’s no JavaScript to call, so a listener added at step 4 may miss the event. A stored value is there whenever you look, and the same code covers warm and cold starts.

<aside class="note-callout note-callout--tip" aria-label="Swipe the app away to test a cold start">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
    <path d="M9 18h6m-5 4h4m-5-7c0-1-.5-1.7-1.4-2.5a6 6 0 1 1 8.8 0c-.9.8-1.4 1.5-1.4 2.5" />
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Tip</p>
    <p>To kill the app without racing the ten seconds, schedule the reminder and run <code>xcrun simctl terminate booted com.example.nudge</code>. With more than one simulator running, replace <code>booted</code> with the one you’re using.</p>
  </div>
</aside>

### 7. Open the same screen from a link

You set the `nudge` scheme in Step 1, and Expo Router turns every file in `src/app` into a URL. So links already work. Open a reminder, press and hold the `nudge:///` line, and copy it. (Two slashes and three both work.) The simulator shares its clipboard with your Mac. Go back to the list, then paste the link into this command in place of the example.

```bash
npx uri-scheme open "nudge://reminder/mjtq1c2x" --ios
```

iOS may ask **Open in “nudge”?** first. Tap **Open**, and the reminder appears. `uri-scheme` is a wrapper, and you can use Apple’s tool directly as well.

```bash
xcrun simctl openurl booted "nudge://reminder/mjtq1c2x"
```

Now swipe the app away and run it again. The reminder opens on a cold start too, but this time there’s no back button. The link started the app at that screen, so the list was never opened.

Fix that with a setting. In `src/app/_layout.tsx`, add this above `RootLayout`.

```tsx
// Put the list underneath when a link opens a reminder directly.
export const unstable_settings = { anchor: 'index' };
```

Expo Router looks for an export with exactly that name. Kill the app and open the link once more. Now the header has a back button that leads to the list. A tapped notification never needed this, because there the app opens the list first and the effect pushes the reminder on top.

Change the end of the link to something made up, such as `nudge://reminder/nope`. You should see **This reminder doesn’t exist.** Any app or web page can open your scheme with whatever it likes, so treat the parameters as untrusted input. Never delete or send something just because a link said so.

<aside class="note-callout" aria-label="Universal links">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>Another app can claim the scheme <code>nudge</code> too, and the link does nothing for someone without the app. <strong>Universal links</strong> fix both by using a normal <code>https</code> address. They need a domain you control that serves an <code>apple-app-site-association</code> file, and the Associated Domains entitlement, which needs a paid Apple Developer account. In Expo the app’s half is <code>ios.associatedDomains</code> in <code>app.json</code>, and the router handles the incoming path the same way. <a href="https://docs.expo.dev/linking/ios-universal-links/">Expo’s universal links guide</a></p>
  </div>
</aside>

## Live with the system

### 8. Notice when notifications are turned off

Someone can say no to the prompt, or turn notifications off later. iOS won’t let you ask again, so the app should say so, open the right Settings page, and check again when they come back.

In `src/app/index.tsx`, replace the `react` and `react-native` imports.

```tsx
import { useCallback, useEffect, useRef, useState } from 'react';
import {
  AppState,
  Button,
  FlatList,
  Linking,
  Pressable,
  StyleSheet,
  Text,
  TextInput,
  View,
  type TextInputInstance,
} from 'react-native';
```

Add state below `reminders`.

```tsx
  const [denied, setDenied] = useState(false);
```

In `refresh`, check the permission after loading the reminders.

```tsx
    const permission = await Notifications.getPermissionsAsync();
    setDenied(!permission.granted && !permission.canAskAgain);
```

Add this effect above `handleAdd`.

```tsx
  useEffect(() => {
    const subscription = AppState.addEventListener('change', (state) => {
      if (state === 'active') refresh();
    });
    return () => subscription.remove();
  }, [refresh]);
```

Then add the message between the buttons’ closing `</View>` and `<FlatList`.

```tsx
      {denied && (
        <View style={styles.warning}>
          <Text style={styles.warningText}>Notifications are off, so reminders stay silent.</Text>
          <Button title="Open Settings" onPress={() => Linking.openSettings()} />
        </View>
      )}
```

`AppState` is React Native’s `scenePhase`, with the values `active`, `inactive`, and `background`. You need it as well as `useFocusEffect`. Going to Settings and back leaves the same screen on top of the stack, so the focus effect doesn’t run again.

In the simulator’s Settings app, go to **Apps**, then **nudge**, then **Notifications**, and turn them off. Return to the app and the message appears. Tap **Open Settings**, turn them back on, and return. The message goes away.

### 9. Keep the badge fresh in the background

Put the number of overdue reminders on the app icon. Add this at the end of `src/reminders.ts`.

```ts
export async function refreshBadge() {
  const reminders = await loadReminders();
  const overdue = reminders.filter((item) => !item.done && item.dueAt <= Date.now());
  await Notifications.setBadgeCountAsync(overdue.length);
}
```

In `src/app/index.tsx`, add `refreshBadge` to the `@/reminders` import, and call it on the last line of `refresh`.

```tsx
    await refreshBadge();
```

Go to the Home Screen. The badge shows how many unfinished reminders are past their time. It’s only right as of the last time you opened the app, though. If a reminder comes due while the app is closed, no JavaScript runs, and the number stays old.

A background task can fix that. Create `src/background.ts`.

```ts
import * as BackgroundTask from 'expo-background-task';
import * as TaskManager from 'expo-task-manager';
import { Alert } from 'react-native';

import { refreshBadge } from '@/reminders';

const REFRESH_BADGE = 'refresh-badge';

// This runs when the file loads. iOS can start the app with no screen on it,
// so a definition inside a component might never run.
TaskManager.defineTask(REFRESH_BADGE, async () => {
  try {
    await refreshBadge();
    console.log('Background task refreshed the badge');
    return BackgroundTask.BackgroundTaskResult.Success;
  } catch {
    return BackgroundTask.BackgroundTaskResult.Failed;
  }
});

async function isAvailable() {
  const status = await BackgroundTask.getStatusAsync();
  return status === BackgroundTask.BackgroundTaskStatus.Available;
}

export async function registerBackgroundTask() {
  // registerTaskAsync throws on the simulator.
  if (!(await isAvailable())) return;
  // Minutes. This is the earliest iOS may run it, not a schedule.
  await BackgroundTask.registerTaskAsync(REFRESH_BADGE, { minimumInterval: 60 });
}

export async function testBackgroundTask() {
  if (!(await isAvailable())) {
    Alert.alert('Not available here', 'Background tasks need a real iPhone.');
    return;
  }
  await BackgroundTask.triggerTaskWorkerForTestingAsync();
}
```

In `src/app/_layout.tsx`, import it at the end of the imports.

```tsx

import { registerBackgroundTask } from '@/background';
```

Register it with a second effect, below the first.

```tsx

  useEffect(() => {
    registerBackgroundTask();
  }, []);
```

In `src/app/index.tsx`, import the test function above the `@/reminders` import.

```tsx
import { testBackgroundTask } from '@/background';
```

Add a button below the `FlatList`. `__DEV__` is true only in development builds, like `#if DEBUG`.

```tsx
      {__DEV__ && <Button title="Test background task" onPress={testBackgroundTask} />}
```

Tap it in the simulator and you’ll get **Not available here**. The simulator has no background task support, so this is the one part that needs an iPhone. Connect one, pick your team under Signing & Capabilities in Xcode, and run `npx expo run:ios --device`. There, the button asks iOS to launch the task, and `Background task refreshed the badge` should appear in the Expo terminal. It only works in debug builds.

Under the hood this is one `BGProcessingTaskRequest`, and it keeps all the limits you’re used to:

- `minimumInterval` sets `earliestBeginDate`. iOS picks the real time from battery, network, and how often the app gets used. It may be overnight, and it may not happen at all.
- All your JavaScript tasks share that single request, and the last one registered decides the interval. In Swift you could register several, and choose the lighter `BGAppRefreshTaskRequest`. Here you’d write a native module for that.
- Swiping the app away stops background tasks until someone opens it again.

So don’t use one to deliver a reminder on time. That’s what the scheduled notification is for, because iOS handles it with none of your code running. A slightly late badge does no harm.

### 10. Know what remote push adds

Nudge doesn’t use push, but here are the pieces for when you need them:

- **The capability.** Set `enableRemoteNotifications` back to `true` and rebuild. You need a paid Apple Developer account.
- **A token.** `getDevicePushTokenAsync()` gives you the APNs device token. `getExpoPushTokenAsync()` gives you a token for Expo’s push service, which talks to APNs and Firebase for you.
- **A server.** The app sends the token to your backend, and the backend sends messages to APNs or Expo with it.

The receiving side is what you’ve already built. The handler, the tap, and `data.url` work the same for a remote notification. Start with Expo’s [push notifications overview](https://docs.expo.dev/push-notifications/overview/) and [setup guide](https://docs.expo.dev/push-notifications/push-notifications-setup/).

## Finished code

<a href="/downloads/react-native/nudge.zip" download>Download the finished Nudge project</a> and compare it with yours. Run `npm install` and `npx expo run:ios` to build it.

Next, [build Embed](/notes/react-native-embed/) and put a React Native screen inside an existing SwiftUI app.

## Try it yourself

1. **Stay quiet when it’s on screen.** `handleNotification` receives the notification. Return `shouldShowBanner: false` when its title starts with `Quiet`, and compare that reminder in the foreground and the background. The handler only gets a say while the app is in front.
2. **Snooze.** Add a button on the reminder screen that moves `dueAt` ten seconds ahead, schedules again with the same identifier, and goes back to the list. Tap the banner, snooze again, and tap the second banner.
3. **Keep the old tap.** With Snooze in place, remove the `clearLastNotificationResponse()` line and predict what the second banner does. Both taps carry the same identifier, so the hook sees nothing new and the reminder stays shut. Put the line back.
4. **Repeat every morning.** Add an **Every day at 9** button. Use the `DAILY` trigger type with `hour: 9` and `minute: 0` in place of `DATE`. What should `dueAt` mean for a reminder that never ends?
