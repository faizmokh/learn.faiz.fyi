---
title: Build a sign-in flow in React Native
description: Build Gate, an app with protected screens, Keychain storage, and an API wrapper that refreshes an expired token once for every waiting request.
tags: [Tutorial, React Native, iOS]
---

You’ll build **Gate**, an app with a sign-in form in front of a private home screen. It talks to a small server on your Mac whose access tokens expire after 15 seconds, so you can watch the app notice, refresh, and carry on.

![Gate’s home screen in the iOS simulator. A white card shows Demo Person and two notices, above a Load again button and a Sign out link.](/images/react-native/gate.png)

This is tutorial 5 in [React Native for iOS developers](/notes/react-native-for-ios-developers/). It uses file-based routes, which [Shelf](/notes/react-native-shelf/) explains. You’ll need a Mac with Xcode 26.4 or later, an iOS simulator, and Node 22.13 or later.

## Start the app and the server

### 1. Create the project

Run these in Terminal. When `reset-project` asks whether to keep the example files, answer `n`.

```sh
npx create-expo-app@latest gate --template default@sdk-58
cd gate
npm run reset-project
npx expo install expo-secure-store
```

The reset leaves two files in `src/app`, `index.tsx` and `_layout.tsx`. In this project, `@/` in an import means the `src` folder.

Start the app with `npx expo start`, then press <kbd>i</kbd> to open it in the simulator. It runs inside **Expo Go**, a ready-made app that loads your JavaScript, and the first launch installs it for you. You should see a line of text telling you to edit `src/app/index.tsx`. Leave this running. Saved edits show up without a rebuild.

### 2. Run a server you can watch

Create `server.mjs` in the project root, next to `package.json`. It’s plain Node with no packages. You won’t edit it again until the experiments, so skim it for the rules and move on.

```js
import { randomUUID } from 'node:crypto';
import { createServer } from 'node:http';

const PORT = 8131;
// Real access tokens often last minutes. 15 seconds lets you watch one expire.
const ACCESS_TOKEN_MS = 15_000;

// A made-up account. A real server stores a password hash, never the password.
const ACCOUNT = { email: 'demo@example.com', password: 'demo-password' };

// Both live in memory, so restarting the server ends every session.
const accessTokens = new Map(); // access token -> time it expires
const refreshTokens = new Set();

function issueTokens() {
  const accessToken = randomUUID();
  const refreshToken = randomUUID();
  accessTokens.set(accessToken, Date.now() + ACCESS_TOKEN_MS);
  refreshTokens.add(refreshToken);
  return { accessToken, refreshToken };
}

async function readBody(request) {
  let text = '';
  for await (const chunk of request) text += chunk;
  return JSON.parse(text || '{}');
}

function isAuthorized(request) {
  const token = request.headers.authorization?.replace('Bearer ', '');
  return (accessTokens.get(token) ?? 0) > Date.now();
}

async function route(request) {
  switch (`${request.method} ${request.url}`) {
    case 'POST /sign-in': {
      const { email, password } = await readBody(request);
      if (email !== ACCOUNT.email || password !== ACCOUNT.password) {
        return [401, { message: 'That email and password do not match.' }];
      }
      return [200, issueTokens()];
    }
    case 'POST /refresh': {
      const { refreshToken } = await readBody(request);
      // delete() returns false for an unknown token, so each one works once.
      if (!refreshTokens.delete(refreshToken)) {
        return [401, { message: 'Your session has ended. Sign in again.' }];
      }
      return [200, issueTokens()];
    }
    case 'POST /sign-out': {
      const { refreshToken } = await readBody(request);
      refreshTokens.delete(refreshToken);
      return [200, {}];
    }
    case 'GET /me':
      if (!isAuthorized(request)) return [401, { message: 'Access token expired.' }];
      return [200, { name: 'Demo Person', email: ACCOUNT.email }];
    case 'GET /notices':
      if (!isAuthorized(request)) return [401, { message: 'Access token expired.' }];
      return [200, ['The pool opens at 7.', 'Gate B is closed on Friday.']];
    default:
      return [404, { message: 'Not found.' }];
  }
}

const server = createServer(async (request, response) => {
  const [status, body] = await route(request);
  console.log(new Date().toLocaleTimeString(), request.method, request.url, status);
  response.writeHead(status, { 'Content-Type': 'application/json' });
  response.end(JSON.stringify(body));
});

// 127.0.0.1 accepts connections from this Mac only, simulators included.
server.listen(PORT, '127.0.0.1', () => {
  console.log(`Gate server on http://127.0.0.1:${PORT}`);
});
```

Open a second Terminal tab in the same folder and run `node server.mjs`. In a third tab, sign in by hand.

```sh
curl -s http://127.0.0.1:8131/sign-in -d '{"email":"demo@example.com","password":"demo-password"}'
```

You get back two random strings. The **access token** goes on every request and lasts 15 seconds. The **refresh token** buys a new pair, once, and then the server forgets it. Keep the server tab visible, because its log is how you’ll check most of this tutorial.

<aside class="note-callout" aria-label="What is demo-only about the server">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>This server is a prop. A real one needs HTTPS, hashed passwords, a limit on password guesses, and a database. The app code you write against it is the part worth keeping.</p>
  </div>
</aside>

## Decide who can see what

### 3. Share the session through context

Several screens need to know whether someone is signed in. In SwiftUI you’d put an object in the environment and read it with `@Environment`. React’s version is **context**: a component provides a value, and anything below it can read that value.

Create `src/session.tsx`.

```tsx
import { createContext, use, useState, type PropsWithChildren } from 'react';

type Status = 'signedOut' | 'signedIn';

type Session = {
  status: Status;
  signIn: () => void;
  signOut: () => void;
};

const SessionContext = createContext<Session | null>(null);

export function useSession() {
  const session = use(SessionContext);
  if (!session) throw new Error('useSession needs a SessionProvider above it.');
  return session;
}

export function SessionProvider({ children }: PropsWithChildren) {
  const [status, setStatus] = useState<Status>('signedOut');

  function signIn() {
    setStatus('signedIn');
  }

  function signOut() {
    setStatus('signedOut');
  }

  return <SessionContext value={{ status, signIn, signOut }}>{children}</SessionContext>;
}
```

`Status` is a union of two exact strings. Treat it like a Swift enum with two cases.

`useSession` is a **custom hook**, which is a function that calls other hooks. Its name starts with `use` so React’s tooling can check it. This one throws a readable error if you forgot the provider, much like a missing `@EnvironmentObject`.

The comparison with SwiftUI breaks on updates. An `@Observable` object redraws a view only when a property that view read has changed. When a context value changes, every component that reads it renders again. That suits a value that changes twice a day. Nothing uses the provider yet, so the app looks the same.

### 4. Put the home screen behind a guard

Replace all of `src/app/index.tsx`. The styles you don’t use yet are for the finished screen.

```tsx
import { Pressable, StyleSheet, Text, View } from 'react-native';

import { useSession } from '@/session';

export default function HomeScreen() {
  const { status, signOut } = useSession();

  return (
    <View style={styles.screen}>
      <Text style={styles.message}>{status}</Text>
      <Pressable accessibilityRole="button" onPress={signOut} style={styles.plainButton}>
        <Text style={styles.plainButtonText}>Sign out</Text>
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, padding: 20, gap: 16, backgroundColor: '#f2f4f8' },
  card: { padding: 20, gap: 8, borderRadius: 16, backgroundColor: 'white' },
  name: { fontSize: 22, fontWeight: '700', color: '#1c2430' },
  notice: { fontSize: 16, color: '#1c2430' },
  message: { textAlign: 'center', color: '#5d6675' },
  button: { padding: 16, borderRadius: 12, alignItems: 'center', backgroundColor: '#27518f' },
  buttonText: { fontSize: 17, fontWeight: '600', color: 'white' },
  plainButton: { padding: 12, alignItems: 'center' },
  plainButtonText: { fontSize: 17, color: '#27518f' },
});
```

Create `src/app/sign-in.tsx` with one button for now.

```tsx
import { Pressable, Text, View } from 'react-native';

import { useSession } from '@/session';

export default function SignInScreen() {
  const { signIn } = useSession();

  return (
    <View style={{ flex: 1, padding: 20 }}>
      <Pressable accessibilityRole="button" onPress={() => signIn()}>
        <Text style={{ fontSize: 17 }}>Let me in</Text>
      </Pressable>
    </View>
  );
}
```

Then replace all of `src/app/_layout.tsx`. `Screens` is its own component because `useSession` only works below the provider.

```tsx
import { Stack } from 'expo-router';

import { SessionProvider, useSession } from '@/session';

export default function RootLayout() {
  return (
    <SessionProvider>
      <Screens />
    </SessionProvider>
  );
}

function Screens() {
  const { status } = useSession();

  return (
    <Stack screenOptions={{ headerTransparent: false }}>
      <Stack.Protected guard={status === 'signedIn'}>
        <Stack.Screen name="index" options={{ title: 'Gate' }} />
      </Stack.Protected>
      <Stack.Protected guard={status === 'signedOut'}>
        <Stack.Screen name="sign-in" options={{ title: 'Sign in' }} />
      </Stack.Protected>
    </Stack>
  );
}
```

Save all three files, and the app opens on **Sign in**. Tap **Let me in** and you land on **Gate**. Tap **Sign out** and you’re back, with no back button leading to the private screen.

Nothing in your code navigates. Signing out turns the `index` guard `false`, so the router removes that screen and shows the first one still allowed. It’s close to a SwiftUI `if` that swaps the root view, except deep links go through the same guards. A guard only hides screens on the phone, so the server still has to check every request. [Protected routes](https://docs.expo.dev/router/advanced/protected/)

## Sign in for real

### 5. Ask the server

Create `src/api.ts`. This file knows about HTTP and tokens, and nothing about React.

```ts
// The simulator shares the Mac's network, so this reaches server.mjs.
const API = 'http://127.0.0.1:8131';

type Tokens = { accessToken: string; refreshToken: string };

let tokens: Tokens | null = null;

export async function signIn(email: string, password: string) {
  const response = await post('/sign-in', { email, password });
  tokens = await readJson<Tokens>(response);
}

function post(path: string, body: object) {
  return fetch(API + path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
}

async function readJson<T>(response: Response): Promise<T> {
  const body = await response.json();
  // fetch only throws when no response arrives. A 401 or 500 lands here.
  if (!response.ok) throw new Error(body.message ?? `Server error ${response.status}`);
  return body as T;
}
```

`fetch` behaves like `URLSession` here. A `401` is a response, not an error, so you check `response.ok` yourself. `as T` is a promise from you to the compiler. Unlike `Codable`, nothing checks the JSON at runtime.

In `src/session.tsx`, add this import below the React one.

```tsx
import * as api from '@/api';
```

Change the `signIn` line in the `Session` type.

```tsx
  signIn: (email: string, password: string) => Promise<void>;
```

Then replace the `signIn` function inside `SessionProvider`.

```tsx
  async function signIn(email: string, password: string) {
    await api.signIn(email, password);
    setStatus('signedIn');
  }
```

In `src/app/sign-in.tsx`, pass a real account to the button by replacing the `Pressable` line.

```tsx
      <Pressable accessibilityRole="button" onPress={() => signIn('demo@example.com', 'demo-password')}>
```

Tap **Let me in**. The home screen appears as before, and now the server logs `POST /sign-in 200`. If it says no, `api.signIn` throws before `setStatus` runs and the guard stays closed.

### 6. Build the form

Replace all of `src/app/sign-in.tsx`.

```tsx
import { useRef, useState } from 'react';
import {
  Pressable,
  StyleSheet,
  Text,
  TextInput,
  View,
  type TextInputInstance,
} from 'react-native';

import { useSession } from '@/session';

type Errors = { email?: string; password?: string; form?: string };

function validate(email: string, password: string): Errors {
  const errors: Errors = {};
  if (!email.includes('@')) errors.email = 'Enter an email address.';
  if (password === '') errors.password = 'Enter your password.';
  return errors;
}

export default function SignInScreen() {
  const { signIn } = useSession();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [errors, setErrors] = useState<Errors>({});
  const [isSending, setIsSending] = useState(false);
  const passwordInput = useRef<TextInputInstance>(null);

  async function handleSubmit(typedPassword: string) {
    if (isSending) return;
    const found = validate(email.trim(), typedPassword);
    setErrors(found);
    if (Object.keys(found).length > 0) return;

    setIsSending(true);
    try {
      await signIn(email.trim(), typedPassword);
    } catch (error) {
      setErrors({ form: error instanceof Error ? error.message : 'Something went wrong.' });
    } finally {
      setIsSending(false);
    }
  }

  return (
    <View style={styles.screen}>
      <TextInput
        accessibilityLabel="Email"
        autoCapitalize="none"
        autoComplete="email"
        autoCorrect={false}
        keyboardType="email-address"
        onChangeText={setEmail}
        onSubmitEditing={() => passwordInput.current?.focus()}
        placeholder="Email"
        placeholderTextColor="#5d6675"
        returnKeyType="next"
        style={styles.input}
        submitBehavior="submit"
        value={email}
      />
      {errors.email && <Text style={styles.error}>{errors.email}</Text>}
      <TextInput
        ref={passwordInput}
        accessibilityLabel="Password"
        autoComplete="current-password"
        onChangeText={setPassword}
        // The event has the final text. State can still be one keystroke behind.
        onSubmitEditing={(event) => handleSubmit(event.nativeEvent.text)}
        placeholder="Password"
        placeholderTextColor="#5d6675"
        returnKeyType="go"
        secureTextEntry
        style={styles.input}
        value={password}
      />
      {errors.password && <Text style={styles.error}>{errors.password}</Text>}
      {errors.form && <Text style={styles.error}>{errors.form}</Text>}
      <Pressable
        accessibilityRole="button"
        disabled={isSending}
        onPress={() => handleSubmit(password)}
        style={[styles.button, isSending && styles.buttonBusy]}
      >
        <Text style={styles.buttonText}>{isSending ? 'Signing in…' : 'Sign in'}</Text>
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, padding: 20, gap: 12, backgroundColor: '#f2f4f8' },
  input: { padding: 14, borderRadius: 12, fontSize: 17, color: '#1c2430', backgroundColor: 'white' },
  error: { fontSize: 14, color: '#a3261b' },
  button: { padding: 16, borderRadius: 12, alignItems: 'center', backgroundColor: '#27518f' },
  buttonBusy: { opacity: 0.5 },
  buttonText: { fontSize: 17, fontWeight: '600', color: 'white' },
});
```

Tap **Sign in** with both fields empty. Two red messages appear, one under each field. Now type `demo@example.com` and press Return on your Mac, or the arrow key at the bottom right of the iOS keyboard. The cursor moves to the password field. Type `wrong` and press Return again. The form shows “That email and password do not match.” and the server logs `POST /sign-in 401`. Try again with `demo-password` and you’re in. If iOS offers to save the password, now or in a later step, tap **Not Now**.

Each field in `Errors` is optional, so an empty object means the form is valid. `{errors.email && <Text>…}` shows the text only when there’s a message, because React draws nothing for `undefined`.

`useRef` holds a reference to the native text field so you can call `focus()` on it, the job `@FocusState` does in SwiftUI. JavaScript can throw any value, so `error` has an unknown type until `instanceof Error` checks it.

## Remember the session

### 7. Keep the tokens in the Keychain

Press <kbd>r</kbd> in the Terminal tab running Expo to reload the app. You’re signed out, because `status` and `tokens` only lived in memory. `expo-secure-store` wraps Keychain Services and saves a string under a key.

In `src/api.ts`, add the import at the very top.

```ts
import * as SecureStore from 'expo-secure-store';
```

Add the key below the `API` line.

```ts
const TOKENS_KEY = 'gate.tokens';
```

Replace the `signIn` function with these three.

```ts
export async function restoreSession(): Promise<boolean> {
  const saved = await SecureStore.getItemAsync(TOKENS_KEY);
  tokens = saved ? (JSON.parse(saved) as Tokens) : null;
  return tokens !== null;
}

export async function signIn(email: string, password: string) {
  const response = await post('/sign-in', { email, password });
  await saveTokens(await readJson<Tokens>(response));
}

export async function signOut() {
  await clearTokens();
}
```

Add these two helpers above `function post`.

```ts
async function saveTokens(next: Tokens) {
  tokens = next;
  await SecureStore.setItemAsync(TOKENS_KEY, JSON.stringify(next));
}

async function clearTokens() {
  tokens = null;
  await SecureStore.deleteItemAsync(TOKENS_KEY);
}
```

The Keychain read is asynchronous, so at launch there’s a moment when the app doesn’t know the answer. Guess `signedOut` and a signed-in person sees the form flash past, so `Status` needs a third case.

Make five edits in `src/session.tsx`. Replace the React import.

```tsx
import { createContext, use, useEffect, useState, type PropsWithChildren } from 'react';
```

Replace the `Status` type.

```tsx
type Status = 'restoring' | 'signedOut' | 'signedIn';
```

Replace the `signOut` line in the `Session` type.

```tsx
  signOut: () => Promise<void>;
```

Replace the `useState` line with the new starting value and an effect that asks the Keychain.

```tsx
  const [status, setStatus] = useState<Status>('restoring');

  useEffect(() => {
    api.restoreSession().then(
      (found) => setStatus(found ? 'signedIn' : 'signedOut'),
      // Treat an unreadable Keychain item as signed out, or the splash never leaves.
      () => setStatus('signedOut'),
    );
  }, []);
```

Replace the `signOut` function.

```tsx
  async function signOut() {
    await api.signOut();
    setStatus('signedOut');
  }
```

`useEffect` with an empty array runs once after the first render, like `.task` on a root view. Without the array it would run after every render.

Hold the splash screen while `status` is `restoring`. In `src/app/_layout.tsx`, replace the first import line with these.

```tsx
import { Stack } from 'expo-router';
import * as SplashScreen from 'expo-splash-screen';
import { useEffect } from 'react';
```

Below the imports, add this call outside any function.

```tsx
// Runs when this file loads, before the first render can hide the splash screen.
SplashScreen.preventAutoHideAsync();
```

In `Screens`, add this between the `useSession` line and `return`.

```tsx

  useEffect(() => {
    if (status !== 'restoring') SplashScreen.hide();
  }, [status]);

  if (status === 'restoring') return null;
```

Sign in, then press <kbd>r</kbd> to reload. You should come back to **Gate** without seeing the form. Swipe Expo Go away in the app switcher, press <kbd>i</kbd> to open the project again, and you’re still in. Sign out, reload, and you get the form.

Effects run after a render, so `SplashScreen.hide()` is called once the right screen is already behind the splash.

<aside class="note-callout" aria-label="Splash screens and Keychain in Expo Go">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>Expo Go shows your app icon where a release build shows your splash screen. Keychain items also survive deleting an app and installing it again with the same bundle ID, so a fresh install can start signed in. Expo warns that this isn’t guaranteed, so don’t build on it. <a href="https://docs.expo.dev/versions/v58.0.0/sdk/securestore/">SecureStore</a></p>
  </div>
</aside>

## Survive an expired token

### 8. Load private data

In `src/api.ts`, add `get` below `signOut`. It sends the access token with the request.

```ts
export async function get<T>(path: string): Promise<T> {
  const used = tokens;
  if (!used) throw new Error('You are signed out.');

  const response = await send(path, used);
  return readJson<T>(response);
}
```

Add `send` above `function post`.

```ts
function send(path: string, { accessToken }: Tokens) {
  return fetch(API + path, { headers: { Authorization: `Bearer ${accessToken}` } });
}
```

In `src/app/index.tsx`, replace everything above `const styles` with this.

```tsx
import { useEffect, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';

import { get } from '@/api';
import { useSession } from '@/session';

type Profile = { name: string; email: string };
type Home = { profile: Profile; notices: string[] };

async function loadHome(): Promise<Home> {
  // Both requests start before either one finishes.
  const [profile, notices] = await Promise.all([get<Profile>('/me'), get<string[]>('/notices')]);
  return { profile, notices };
}

export default function HomeScreen() {
  const { signOut } = useSession();
  const [home, setHome] = useState<Home>();
  const [message, setMessage] = useState('Loading…');

  async function handleLoad() {
    setMessage('Loading…');
    try {
      setHome(await loadHome());
      setMessage(`Loaded at ${new Date().toLocaleTimeString()}`);
    } catch (error) {
      setMessage(error instanceof Error ? error.message : 'Something went wrong.');
    }
  }

  useEffect(() => {
    handleLoad();
  }, []);

  return (
    <View style={styles.screen}>
      {home && (
        <View style={styles.card}>
          <Text style={styles.name}>{home.profile.name}</Text>
          {home.notices.map((notice) => (
            <Text key={notice} style={styles.notice}>{notice}</Text>
          ))}
        </View>
      )}
      <Text style={styles.message}>{message}</Text>
      <Pressable accessibilityRole="button" onPress={handleLoad} style={styles.button}>
        <Text style={styles.buttonText}>Load again</Text>
      </Pressable>
      <Pressable accessibilityRole="button" onPress={signOut} style={styles.plainButton}>
        <Text style={styles.plainButtonText}>Sign out</Text>
      </Pressable>
    </View>
  );
}

```

`Promise.all` is two `async let` lines and one `await`. It fails as soon as either request fails.

The home screen may now say “You are signed out.” even though you didn’t sign out. Saving `api.ts` ran the file again, which set `tokens` back to `null` while the screen stayed up. You’ll see this after later edits too, and a reload clears it, because it reads the Keychain again.

Sign out and back in for a fresh pair of tokens. A card shows “Demo Person” and two notices, and the server logs a `200` for `/me` and `/notices`. Wait 15 seconds and tap **Load again**. The message becomes “Access token expired.” and the log shows two `401`s.

### 9. Refresh and retry

On a `401`, trade the refresh token for a new pair and send the request again. In `src/api.ts`, replace the last two lines of `get`, from `const response` through `return`.

```ts
  let response = await send(path, used);
  if (response.status === 401) {
    // Retry once. A second 401 becomes an error in readJson.
    response = await send(path, await refresh(used));
  }
  return readJson<T>(response);
```

Add `refresh` above `async function saveTokens`.

```ts
async function refresh(used: Tokens): Promise<Tokens> {
  const response = await post('/refresh', { refreshToken: used.refreshToken });
  const fresh = await readJson<Tokens>(response);
  await saveTokens(fresh);
  return fresh;
}
```

Press <kbd>r</kbd> in the Expo tab. The app restores your saved tokens and loads the home screen, and by now the access token has expired. You’d expect a refresh to sort that out. Instead, the message says “Your session has ended. Sign in again.” Look at the server log, shown here without the times.

```text
GET /me 401
GET /notices 401
POST /refresh 200
POST /refresh 401
GET /me 200
```

Both requests failed together, so both tried to refresh with the same one-use token. The first won and even finished its retry. The second got a `401`, and `Promise.all` reported it.

### 10. Share one refresh

A promise is like a `Task` you can hold on to. Any number of callers can `await` the same one, and they all get its result. So keep the refresh in a variable where both requests can reach it. Add this below `let tokens` in `src/api.ts`.

```ts
let refreshing: Promise<Tokens> | null = null;
```

Add `freshTokens` above `async function refresh`.

```ts
function freshTokens(used: Tokens): Promise<Tokens> {
  // Another request finished a refresh while this one was in the air.
  if (tokens && tokens !== used) return Promise.resolve(tokens);

  // ??= assigns only when refreshing is null, so later callers join the first.
  refreshing ??= refresh(used).finally(() => {
    refreshing = null;
  });
  return refreshing;
}
```

In `get`, call it in place of `refresh`.

```ts
    response = await send(path, await freshTokens(used));
```

Wait 15 seconds after the last load, then press <kbd>r</kbd> again. The card is back, and the log has one refresh between the failures and the retries.

```text
GET /me 401
GET /notices 401
POST /refresh 200
GET /me 200
GET /notices 200
```

Call the old pair A and the new pair B.

| Event | `tokens` | `refreshing` | What happens |
| --- | --- | --- | --- |
| Both requests leave | A | `null` | Each remembers `used = A`. |
| `/me` returns 401 | A | `null` | `tokens` is still A, so it starts a refresh. |
| `/notices` returns 401 | A | a promise | `??=` leaves it alone. This request waits on the same promise. |
| The refresh returns | B | a promise, then `null` | Both callers receive B and retry. |

If `/notices` is slow, its `401` can arrive after that last row, when `refreshing` is `null` again. The first line of `freshTokens` covers that. `tokens` is B, `used` is A, so it hands back B without a second refresh.

You don’t need a lock or an actor. JavaScript runs on one thread and only switches tasks at an `await`, and there isn’t one between checking `refreshing` and assigning it.

### 11. End the session properly

Signing out leaves a working refresh token on the server, and a session the server has ended leaves you stuck on the home screen. Fix both.

In `src/api.ts`, replace `signOut`.

```ts
export async function signOut() {
  const old = tokens;
  await clearTokens();
  // The phone is signed out either way, so a failed request changes nothing here.
  if (old) post('/sign-out', { refreshToken: old.refreshToken }).catch(() => {});
}
```

Below `let refreshing`, add a way for this file to report that the session is over.

```ts
let onSessionEnded = () => {};

export function setSessionEndedHandler(handler: () => void) {
  onSessionEnded = handler;
}
```

Replace the `refresh` function.

```ts
async function refresh(used: Tokens): Promise<Tokens> {
  const response = await post('/refresh', { refreshToken: used.refreshToken });
  // The user signed out while we waited. Don't bring the session back.
  if (tokens !== used) throw new Error('You are signed out.');

  if (response.status === 401) {
    await clearTokens();
    onSessionEnded();
  }
  const fresh = await readJson<Tokens>(response);
  await saveTokens(fresh);
  return fresh;
}
```

Only a `401` ends the session. If the phone is offline, `fetch` throws, `refresh` passes the error along, and the tokens stay put for the next try.

In `src/session.tsx`, add this as the first line inside the `useEffect`.

```tsx
    api.setSessionEndedHandler(() => setStatus('signedOut'));
```

Press <kbd>r</kbd> once more so the card loads. Restart the server with <span class="key-chord"><kbd>Ctrl</kbd><span class="key-chord-join">+</span><kbd>C</kbd></span> and `node server.mjs`, which makes it forget every token, then tap **Load again**. The log shows two `401`s and one `POST /refresh 401`, and the app returns to the form. The handler set `status`, and the guard from Step 4 did the rest.

Sign in again and tap **Sign out**. This time the server logs `POST /sign-out 200`.

## Finished code

<a href="/downloads/react-native/gate.zip" download>Download the finished Gate project</a>. Unzip it, run `npm install`, then start `node server.mjs` and `npx expo start` in two tabs.

Next, [build Snap](/notes/react-native-snap/), a photo journal that asks for the camera and your location.

## Try it yourself

1. **Bring back the double refresh**

   In `get`, change `freshTokens(used)` back to `refresh(used)`. Wait 15 seconds and press <kbd>r</kbd>. Predict how many `POST /refresh` lines you’ll see, which status each one gets, and where you end up. I landed on the sign-in form every time I tried it. The losing request’s `401` was handled before the winner had saved its new pair, so `refresh` decided the session was over. Restore `freshTokens(used)` and reload. If you still get the form, sign in again.

2. **Go offline during a refresh**

   Sign in, wait 15 seconds, stop the server, and tap **Load again**. Are you signed out? You should stay on the home screen with “Could not connect to the server” in the message, because no `401` arrived. Start the server and tap again. You’ll land on the form, since the restarted server has forgotten your refresh token.

3. **Make the token last**

   In `server.mjs`, change `15_000` to `60_000` and restart the server. Sign in and tap **Load again** after 30 seconds, then after 70. Which tap logs a refresh? Restore `15_000`.
