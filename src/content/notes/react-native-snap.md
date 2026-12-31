---
title: Build a photo journal with the camera and location
description: Build Snap, a React Native photo journal, and learn permission states, saving files, and how app.json turns into Info.plist.
tags: [Tutorial, React Native, iOS]
---

You’ll build **Snap**, a photo journal. Take a photo or pick one, keep it in the app, and add where you were. Along the way you’ll handle every answer a person can give to a permission prompt, and find out who writes `Info.plist` when you never open Xcode.

![Snap in the iOS simulator. Camera and Library buttons sit above a three-column grid of photos.](/images/react-native/snap.png)

This is tutorial 6 in [React Native for iOS developers](/notes/react-native-for-ios-developers/). It uses file-based routes and `FlatList`, which [Shelf](/notes/react-native-shelf/) explains. You’ll need a Mac with Xcode 26.4 or later, an iOS simulator, and Node 22.13 or later. The last step makes a native build, which needs [CocoaPods](https://cocoapods.org/) (`brew install cocoapods`).

The simulator has no camera. You’ll start with the photo library so the whole app works there, then add the camera.

## Keep a photo

### 1. Create the project

Run these in Terminal. When `reset-project` asks whether to keep the example files, answer `n`.

```sh
npx create-expo-app@latest snap --template default@sdk-58
cd snap
npm run reset-project
npx expo install expo-camera expo-file-system expo-image-picker expo-location
```

Start the app with `npx expo start`, then press <kbd>i</kbd> to open it in the simulator. It runs inside **Expo Go**, a ready-made app that loads your JavaScript. You should see a line of text telling you to edit `src/app/index.tsx`. Leave this running.

### 2. Save a picked photo

The photo picker hands you a copy in the app’s cache directory, and iOS can empty that whenever it needs space. Your first job is moving the file to Documents and writing down that it’s there.

Create `src/photos.ts`. In this project, `@/` in an import means the `src` folder.

```ts
import { Directory, File, Paths } from 'expo-file-system';

export type Photo = {
  id: string;
  // A name, not a full path. iOS can move the app's container between installs.
  fileName: string;
  savedAt: number;
  place?: { latitude: number; longitude: number };
};

const folder = new Directory(Paths.document, 'photos');
const journal = new File(Paths.document, 'journal.json');

export function listPhotos(): Photo[] {
  if (!journal.exists) return [];
  return JSON.parse(journal.textSync()) as Photo[];
}

export async function addPhoto(cacheUri: string) {
  // idempotent means "fine if it already exists".
  folder.create({ idempotent: true });

  const source = new File(cacheUri);
  const now = Date.now();
  const fileName = `${now}${source.extension}`;
  // File first, record second. A crash in between leaves no broken tile.
  await source.move(new File(folder, fileName));
  saveAll([{ id: String(now), fileName, savedAt: now }, ...listPhotos()]);
}

export function photoUri(photo: Photo) {
  return new File(folder, photo.fileName).uri;
}

function saveAll(photos: Photo[]) {
  journal.writeSync(JSON.stringify(photos));
}
```

`Paths.document` and `Paths.cache` are the same folders `FileManager` gives you. A `File` is a reference, like a `URL`. Making one doesn’t touch the disk.

The `?` after `place` makes it optional. `[{ … }, ...listPhotos()]` builds a new array with the new photo first, followed by everything `listPhotos()` returned.

The journal is one small JSON file, read and written in one go. That’s fine for a small journal. If you want to search it, use SQLite as [Pack](/notes/react-native-pack/) does.

Replace all of `src/app/_layout.tsx`.

```tsx
import { Stack } from 'expo-router';

export default function RootLayout() {
  return (
    <Stack screenOptions={{ headerTransparent: false }}>
      <Stack.Screen name="index" options={{ title: 'Snap' }} />
    </Stack>
  );
}
```

Then replace all of `src/app/index.tsx`.

```tsx
import { Image } from 'expo-image';
import * as ImagePicker from 'expo-image-picker';
import { useState } from 'react';
import { FlatList, Pressable, StyleSheet, Text, View } from 'react-native';

import { addPhoto, listPhotos, photoUri } from '@/photos';

export default function GridScreen() {
  const [photos, setPhotos] = useState(listPhotos);

  async function handleImport() {
    const result = await ImagePicker.launchImageLibraryAsync({ mediaTypes: ['images'] });
    if (result.canceled) return;
    await addPhoto(result.assets[0].uri);
    setPhotos(listPhotos());
  }

  return (
    <View style={styles.screen}>
      <View style={styles.actions}>
        <Pressable accessibilityRole="button" onPress={handleImport} style={styles.button}>
          <Text style={styles.buttonText}>Library</Text>
        </Pressable>
      </View>
      <FlatList
        data={photos}
        keyExtractor={(photo) => photo.id}
        numColumns={3}
        renderItem={({ item }) => (
          <View style={styles.tile}>
            <Image source={photoUri(item)} style={styles.image} />
          </View>
        )}
        ListEmptyComponent={<Text style={styles.empty}>No photos yet.</Text>}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: '#f8f5fa' },
  actions: { flexDirection: 'row', gap: 12, padding: 16 },
  button: {
    flex: 1,
    padding: 14,
    borderRadius: 12,
    alignItems: 'center',
    backgroundColor: '#6a3d7c',
  },
  buttonText: { fontSize: 17, fontWeight: '600', color: 'white' },
  // A third of the row each, even when the last row has one photo.
  tile: { width: '33.33%', aspectRatio: 1, padding: 1 },
  image: { flex: 1, backgroundColor: '#ded5e3' },
  empty: { margin: 24, textAlign: 'center', color: '#6b6072' },
});
```

Tap **Library** and pick a photo. The picker can take a few seconds to load the first time. Your photo shows up in the grid. Now swipe Expo Go away in the app switcher and press <kbd>i</kbd> in Terminal to open the project again. The photo is still there, because `useState(listPhotos)` reads the journal on the first render.

You never asked for permission. The picker is `PHPickerViewController` running in its own process, so the app only sees what the person chose. Wait to ask for library access until you need to browse the library yourself.

<aside class="note-callout" aria-label="Why the file name is stored">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>iOS puts each app in a folder with a random ID, and that ID can change when the app is updated or reinstalled. A saved absolute path then points nowhere. Snap saves only the file name and builds the full path when it needs one.</p>
  </div>
</aside>

## Look at one photo

### 3. Open it and delete it

In `src/photos.ts`, add this above `export function photoUri`.

```ts
export function deletePhoto(id: string) {
  const photos = listPhotos();
  const photo = photos.find((candidate) => candidate.id === id);
  if (!photo) return;

  // Record first, file second, for the same reason in reverse.
  saveAll(photos.filter((candidate) => candidate.id !== id));
  const file = new File(folder, photo.fileName);
  if (file.exists) file.delete();
}
```

A journal entry should never point at a missing file, so deleting works in the opposite order to adding. If the app dies between the two lines, the worst you get is a file nobody lists.

Create `src/app/photo/[id].tsx`. Make the `photo` folder too. The brackets mean the file name is a parameter, so `/photo/42` opens this screen with `id` set to `"42"`.

```tsx
import { Image } from 'expo-image';
import { router, useLocalSearchParams } from 'expo-router';
import { useState } from 'react';
import { Alert, Pressable, ScrollView, StyleSheet, Text } from 'react-native';

import { deletePhoto, listPhotos, photoUri } from '@/photos';

export default function PhotoScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const [photo] = useState(() => listPhotos().find((candidate) => candidate.id === id));

  if (!photo) return <Text style={styles.detail}>This photo is gone.</Text>;

  function handleDelete() {
    Alert.alert('Delete this photo?', 'You can’t undo this.', [
      { text: 'Cancel', style: 'cancel' },
      {
        text: 'Delete',
        style: 'destructive',
        onPress: () => {
          deletePhoto(id);
          router.back();
        },
      },
    ]);
  }

  return (
    <ScrollView style={styles.screen}>
      <Image contentFit="contain" source={photoUri(photo)} style={styles.image} />
      <Text style={styles.detail}>{new Date(photo.savedAt).toLocaleString()}</Text>
      <Pressable accessibilityRole="button" onPress={handleDelete} style={styles.action}>
        <Text style={[styles.actionText, styles.delete]}>Delete</Text>
      </Pressable>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: '#f8f5fa' },
  image: { width: '100%', height: 420, backgroundColor: 'black' },
  detail: { marginTop: 16, textAlign: 'center', fontSize: 16, color: '#2c2433' },
  action: { padding: 16, alignItems: 'center' },
  actionText: { fontSize: 17, color: '#6a3d7c' },
  delete: { color: '#b3261e' },
});
```

`useState` got a function this time. React calls it once, on the first render, so the journal isn’t read again every time the screen redraws.

In `src/app/_layout.tsx`, give the screen a title by adding this below the `index` line.

```tsx
      <Stack.Screen name="photo/[id]" options={{ title: 'Photo' }} />
```

In `src/app/index.tsx`, add this below the `expo-image-picker` import.

```tsx
import { Link, useFocusEffect } from 'expo-router';
```

Replace the `react` import and the `@/photos` import with these.

```tsx
import { useCallback, useState } from 'react';
```

```tsx
import { addPhoto, listPhotos, photoUri, type Photo } from '@/photos';
```

Replace the `useState` line in `GridScreen`.

```tsx
  const [photos, setPhotos] = useState<Photo[]>([]);

  // Runs each time this screen comes to the front, like viewWillAppear.
  useFocusEffect(
    useCallback(() => {
      setPhotos(listPhotos());
    }, []),
  );
```

Then replace the whole `renderItem` prop.

```tsx
        renderItem={({ item }) => (
          <Link href={{ pathname: '/photo/[id]', params: { id: item.id } }} asChild>
            <Pressable
              accessibilityLabel={`Photo from ${new Date(item.savedAt).toLocaleString()}`}
              style={styles.tile}
            >
              <Image source={photoUri(item)} style={styles.image} />
            </Pressable>
          </Link>
        )}
```

Tap a photo to open it, then tap **Delete** and confirm. You return to the grid and the photo is gone.

The grid never unmounted. It was sitting under the detail screen with its old list, the way a `UINavigationController` keeps the previous view controller. `useFocusEffect` runs when the screen comes back to the front. It also runs again if it receives a different function, and a component normally makes new functions on every render. `useCallback` keeps the same one, so reading the journal doesn’t set off another read.

## Ask for location

### 4. Handle both answers

Ask when the person taps something that needs the permission. They know why you’re asking, and you only get one try. After the first refusal, iOS won’t show its prompt again.

Create `src/permission-notice.tsx`. Both permissions in this app will use it.

```tsx
import { Linking, Pressable, StyleSheet, Text, View } from 'react-native';

type Props = {
  message: string;
  canAskAgain: boolean;
  onAsk: () => void;
};

export function PermissionNotice({ message, canAskAgain, onAsk }: Props) {
  return (
    <View style={styles.box}>
      <Text style={styles.message}>{message}</Text>
      <Pressable
        accessibilityRole="button"
        // After a refusal iOS never shows its prompt again, so Settings is the only way.
        onPress={canAskAgain ? onAsk : () => Linking.openSettings()}
        style={styles.button}
      >
        <Text style={styles.buttonText}>{canAskAgain ? 'Continue' : 'Open Settings'}</Text>
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  box: { padding: 24, gap: 16 },
  message: { fontSize: 17, lineHeight: 24, textAlign: 'center', color: '#2c2433' },
  button: { padding: 16, borderRadius: 12, alignItems: 'center', backgroundColor: '#6a3d7c' },
  buttonText: { fontSize: 17, fontWeight: '600', color: 'white' },
});
```

In `src/photos.ts`, add this above `export function deletePhoto`.

```ts
export function setPlace(id: string, place: Photo['place']) {
  saveAll(listPhotos().map((photo) => (photo.id === id ? { ...photo, place } : photo)));
}
```

`...photo, place` copies every field and then replaces one, like copying a Swift struct and changing a property.

Now edit `src/app/photo/[id].tsx`. Add this import below the `expo-image` one.

```tsx
import * as Location from 'expo-location';
```

Replace the `@/photos` import with these two lines.

```tsx
import { PermissionNotice } from '@/permission-notice';
import { deletePhoto, listPhotos, photoUri, setPlace } from '@/photos';
```

Replace the `useState` line.

```tsx
  const [photo, setPhoto] = useState(() => listPhotos().find((candidate) => candidate.id === id));
  const [isLocating, setIsLocating] = useState(false);
  const [isRefused, setIsRefused] = useState(false);
```

Add this function above `function handleDelete`.

```tsx
  async function handleAddPlace() {
    const permission = await Location.requestForegroundPermissionsAsync();
    setIsRefused(!permission.granted);
    if (!permission.granted) return;

    setIsLocating(true);
    try {
      const { coords } = await Location.getCurrentPositionAsync();
      setPlace(id, { latitude: coords.latitude, longitude: coords.longitude });
      setPhoto(listPhotos().find((candidate) => candidate.id === id));
    } catch {
      Alert.alert('No location', 'Your location is not available right now.');
    } finally {
      setIsLocating(false);
    }
  }
```

Then add the place and its button above the **Delete** `Pressable`.

```tsx
      {photo.place && (
        <Text style={styles.detail}>
          {photo.place.latitude.toFixed(4)}, {photo.place.longitude.toFixed(4)}
        </Text>
      )}
      {isRefused ? (
        <PermissionNotice
          message="Location access is off for Snap."
          canAskAgain={false}
          onAsk={handleAddPlace}
        />
      ) : (
        <Pressable
          accessibilityRole="button"
          disabled={isLocating}
          onPress={handleAddPlace}
          style={styles.action}
        >
          <Text style={styles.actionText}>{isLocating ? 'Finding you…' : 'Add where I am'}</Text>
        </Pressable>
      )}
```

Give the simulator a location first. Run this in another Terminal tab.

```sh
xcrun simctl location booted set 3.1390,101.6869
```

Open a photo and tap **Add where I am**. Choose **Don’t Allow**. The button is replaced by a message and **Open Settings**. Tap it. If you land on the main Settings list, scroll down to **Apps**, then **Expo Go**. Set **Location** to **While Using the App**. Go back to Snap, open the photo again, and tap **Add where I am**. The coordinates `3.1390, 101.6869` appear under the date. Go back to the grid and open the photo once more. They’re saved. If iOS closed Expo Go while you were in Settings, press <kbd>i</kbd> in Terminal to open Snap again.

`requestForegroundPermissionsAsync` is safe to call every time. It shows the prompt only if the person hasn’t answered yet, and otherwise returns the current answer straight away.

<aside class="note-callout note-callout--tip" aria-label="Resetting permissions">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
    <path d="M9 18h6m-5 4h4m-5-7c0-1-.5-1.7-1.4-2.5a6 6 0 1 1 8.8 0c-.9.8-1.4 1.5-1.4 2.5" />
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Tip</p>
    <p>To get the prompts back, run <code>xcrun simctl privacy booted reset all host.exp.Exponent</code>. It clears every answer you’ve given Expo Go, and may close the app.</p>
  </div>
</aside>

## Use the camera

### 5. Read all the permission states

Create `src/app/camera.tsx`.

```tsx
import { CameraView, useCameraPermissions } from 'expo-camera';
import { StyleSheet, View } from 'react-native';

import { PermissionNotice } from '@/permission-notice';

export default function CameraScreen() {
  const [permission, requestPermission] = useCameraPermissions();

  // null means the status is still being read, not that access was refused.
  if (!permission) return null;

  if (!permission.granted) {
    return (
      <PermissionNotice
        message="Snap uses the camera to add photos to your journal."
        canAskAgain={permission.canAskAgain}
        onAsk={requestPermission}
      />
    );
  }

  return (
    <View style={styles.screen}>
      <CameraView style={styles.camera} />
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: 'black' },
  camera: { flex: 1 },
  problem: { padding: 16, textAlign: 'center', color: 'white' },
  shutter: {
    width: 72,
    height: 72,
    margin: 32,
    alignSelf: 'center',
    borderRadius: 36,
    borderWidth: 5,
    borderColor: '#b79bc2',
    backgroundColor: 'white',
  },
  shutterBusy: { opacity: 0.4 },
});
```

In `src/app/_layout.tsx`, add this screen between the other two.

```tsx
      <Stack.Screen name="camera" options={{ title: 'Camera' }} />
```

In `src/app/index.tsx`, add a button that opens it, right after `<View style={styles.actions}>`.

```tsx
        <Link href="/camera" asChild>
          <Pressable accessibilityRole="button" style={styles.button}>
            <Text style={styles.buttonText}>Camera</Text>
          </Pressable>
        </Link>
```

Tap **Camera**, then **Continue**, then **Don’t Allow**. The button changes to **Open Settings**. The hook gives you one object, and the screen depends on these values.

| `permission` | `granted` | `canAskAgain` | What Snap shows |
| --- | --- | --- | --- |
| `null` | | | Nothing. The status is still loading. |
| Never asked | `false` | `true` | **Continue**, which opens the iOS prompt. |
| Refused | `false` | `false` | **Open Settings**. |
| Allowed | `true` | `true` | The camera. |

On iOS one refusal is permanent, so “denied” and “denied for good” are the same row. Android can let you ask a second time, and then `granted` is `false` while `canAskAgain` stays `true`. Checking `canAskAgain` covers both.

Turn on the camera for Expo Go in Settings, in the same place as before. iOS quits the app when you flip this switch, so press <kbd>i</kbd> to open Snap again. Tap **Camera** and you get a black screen, which is the simulator’s missing camera.

### 6. Take the photo

In `src/app/camera.tsx`, replace the `StyleSheet, View` import with these three lines.

```tsx
import { router } from 'expo-router';
import { useRef, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
```

Below the `@/permission-notice` import, add the function that saves photos.

```tsx
import { addPhoto } from '@/photos';
```

Below the `useCameraPermissions` line, add the state.

```tsx
  const camera = useRef<CameraView>(null);
  const [isSaving, setIsSaving] = useState(false);
  const [problem, setProblem] = useState('');
```

Hooks have to run in the same order on every render, so these go above the early returns, never below them.

Add this function above the last `return`.

```tsx
  async function handleShutter() {
    setIsSaving(true);
    try {
      const picture = await camera.current?.takePictureAsync({ quality: 0.8 });
      if (!picture) return;
      await addPhoto(picture.uri);
      router.back();
    } catch (error) {
      setProblem(error instanceof Error ? error.message : 'Could not take the photo.');
    } finally {
      setIsSaving(false);
    }
  }
```

Replace the `<CameraView style={styles.camera} />` line.

```tsx
      <CameraView ref={camera} style={styles.camera} />
      {problem !== '' && <Text style={styles.problem}>{problem}</Text>}
      <Pressable
        accessibilityLabel="Take photo"
        accessibilityRole="button"
        disabled={isSaving}
        onPress={handleShutter}
        style={[styles.shutter, isSaving && styles.shutterBusy]}
      />
```

Tap **Camera** and press the shutter. You go back to the grid with a new tile. In the simulator, `expo-camera` makes a stand-in picture, a small black square with the date on it. It takes the same route as a real photo, from the cache through `addPhoto` to the grid.

`useRef` holds the native camera view so you can call a method on it. `camera.current` is `null` until the view exists, which is why there’s a `?.` before `takePictureAsync`.

For a real picture, install Expo Go on your iPhone, put it on the same Wi-Fi as your Mac, and scan the code in the Expo tab. I ran everything here in the simulator and haven’t tested capture on a phone.

## Write Info.plist without opening it

### 7. Say why you’re asking

The prompts have talked about Expo Go so far, because its `Info.plist` is the one in use. Your own app needs its own sentences. Ask Expo what it would write today.

```sh
npx expo config --type introspect | grep UsageDescription
```

Look for seven sentences, each printed twice because Expo shows both its result and its working copy. They have text like “Allow $(PRODUCT_NAME) to access your camera”, and they cover the camera, microphone, photos, motion, and three kinds of location. Ignore the line ending in `Dictionary`, which has no sentence in it. The packages you installed added them. Each has a **config plugin**, a function that edits the native project as it’s generated.

In `app.json`, replace the `ios` object.

```json
    "ios": {
      "icon": "./assets/expo.icon",
      "bundleIdentifier": "com.example.snap"
    },
```

In the `plugins` array, add a comma after the `]` that closes the `expo-splash-screen` entry, then add these after it.

```json
      [
        "expo-camera",
        {
          "cameraPermission": "Snap uses the camera to add photos to your journal.",
          "microphonePermission": false,
          "recordAudioAndroid": false
        }
      ],
      [
        "expo-image-picker",
        {
          "photosPermission": "Snap opens your library so you can pick a photo.",
          "microphonePermission": false
        }
      ],
      [
        "expo-location",
        {
          "locationWhenInUsePermission": "Snap saves where you are with the photo you choose.",
          "locationAlwaysAndWhenInUsePermission": false,
          "locationAlwaysPermission": false,
          "motionUsagePermission": false
        }
      ]
```

Run the `grep` again. Three sentences are left, all yours, plus that `Dictionary` line. `false` told a plugin to drop its key.

<aside class="note-callout" aria-label="When Apple asks for a missing key">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>A package can contain code for a permission your app never asks for. If that happens, Apple’s <a href="https://developer.apple.com/forums/thread/744965">ITMS-90683 message</a> after an upload says a purpose string is still required. Replace that key’s <code>false</code> with an honest sentence and build again.</p>
  </div>
</aside>

### 8. Build your own app

Stop the Expo server with <span class="key-chord"><kbd>Ctrl</kbd><span class="key-chord-join">+</span><kbd>C</kbd></span>. Generate the Xcode project and look for the sentence you wrote.

```sh
npx expo prebuild --platform ios
grep -A1 NSCamera ios/snap/Info.plist
```

```text
	<key>NSCameraUsageDescription</key>
	<string>Snap uses the camera to add photos to your journal.</string>
```

`ios` is build output. The project’s `.gitignore` already skips it, and `npx expo prebuild --clean` deletes it and makes a new one. An edit you make to that `Info.plist` in Xcode disappears with it, so changes belong in `app.json`.

Build it and install it on the simulator. The first build takes a few minutes, and then the same command starts the dev server.

```sh
npx expo run:ios
```

Snap opens as its own app with an empty journal, because it’s a different app from Expo Go and has its own Documents folder. Tap **Camera**, then **Continue**. The prompt now names your app, “snap” from `name` in `app.json`, and shows your sentence.

A usage description lives in the binary. Change one in `app.json` and reloading JavaScript does nothing. You have to run `prebuild` and build again.

## Finished code

<a href="/downloads/react-native/snap.zip" download>Download the finished Snap project</a>. Unzip it, run `npm install`, then `npx expo start`.

Next, [build Feed](/notes/react-native-feed/), a deliberately slow list that you’ll measure and fix.

## Try it yourself

1. **Lose a photo on purpose**

   In `addPhoto`, comment out the `await source.move(…)` line and import a photo. What does the new tile look like? You should see a plain tile in the image’s background color, because the record points at a file that isn’t there. Open that photo and delete it. The `file.exists` check keeps the delete from failing. Restore the line.

2. **Remove the focus effect**

   In `src/app/index.tsx`, import `useEffect` from `react` and replace the whole `useFocusEffect` call with `useEffect(() => { setPhotos(listPhotos()); }, []);`. Delete a photo and go back. Is it still in the grid? The effect ran once when the grid first appeared and doesn’t run on return. Put `useFocusEffect` back.

3. **Use the front camera**

   On a phone, add `facing="front"` to `CameraView`, then try it with `mirror` as well. Predict which way text in the photo reads each time.

4. **Move to London**

   Run `xcrun simctl location booted set 51.5074,-0.1278`. Open a photo that already has a place. Do its coordinates change? They stay, because the journal holds a copy from when you tapped. Tap **Add where I am** and they update to `51.5074, -0.1278`.
