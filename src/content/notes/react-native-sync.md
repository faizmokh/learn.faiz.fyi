---
title: Build an offline-first notes app in React Native
description: Write to SQLite first, sync through an outbox, and handle lost replies, deletes, and conflicts with a small local server.
tags: [Tutorial, React Native, iOS]
---

You’ll build **Sync**, a notes app that keeps working when the server doesn’t. Every edit goes to SQLite on the phone first. A small sync engine then sends it to a server that runs on your Mac. You’ll stop the server, throw away a reply, kill the app, and edit the same note from a second device, and no text gets lost.

![The Notes app with a message that the server can’t be reached, one note labeled Waiting, one labeled Conflict, and one already synced](/images/react-native/sync.png)

This is part of the [React Native for iOS developers](/notes/react-native-for-ios-developers/) series and works on its own. If components, state, and effects are new to you, build [Sip](/notes/react-native-sip/) first. [Pack](/notes/react-native-pack/) covers SQLite more slowly.

You’ll need Xcode with an iOS simulator, and Node 22.13 or later. The app runs in Expo Go, so there’s no native build.

## Set up both ends

### 1. Create the app and the server

Create the project. When `reset-project` asks about keeping the example files, answer `n`.

```bash
npx create-expo-app@latest sync --template default@sdk-58
cd sync
npm run reset-project
npx expo install expo-sqlite expo-crypto @react-native-community/netinfo
```

The server is plain Node and isn’t the lesson, so copy it. <a href="/downloads/react-native/sync.zip" download>Download the finished Sync project</a>, unzip it in your Downloads folder, and copy its `server` folder into yours, next to `package.json`. `index.mjs` is the server, and `other-device.mjs` plays a second phone later.

This is the part of `server/index.mjs` that matters.

```js
function saveNote({ requestId, id, baseVersion, text, deleted }) {
  // Same request ID, same answer. The note isn't written a second time.
  const earlier = data.replies[requestId];
  if (earlier) return { status: 200, body: earlier, label: 'repeat' };

  const current = data.notes[id];
  // A note the server has never seen counts as version 0.
  if (baseVersion !== (current?.version ?? 0)) {
    return { status: 409, body: { note: current ?? null }, label: 'conflict' };
  }

  data.counter += 1;
  data.notes[id] = { id, text, deleted, version: data.counter };
  data.replies[requestId] = { version: data.counter };
  // The note and its reply go to disk together, so a restart can't split them.
  writeFileSync(FILE, JSON.stringify(data, null, 2));
  return { status: 200, body: data.replies[requestId], label: `saved v${data.counter}` };
}
```

There’s one `counter`. Each accepted write takes the next number, and that number becomes the note’s **version**. The server also remembers its reply to every request ID, and refuses a write based on an old version. You’ll see why in Steps 5 and 11.

Run it in its own terminal tab, and keep that tab visible. You’ll read this log all the way through.

```bash
node server/index.mjs
```

Check it from a second tab.

```bash
curl 'http://localhost:8140/changes?since=0'
```

You should get `{"notes":[],"cursor":0}`. Notes are saved to `server/data.json`, so you can stop the server to play offline without losing them.

## Save on the phone first

### 2. Keep notes in SQLite

Create `src/database.ts`.

```ts
import * as Crypto from 'expo-crypto';
import type { SQLiteDatabase } from 'expo-sqlite';

export type Note = {
  id: string;
  text: string;
  deleted: number;
  version: number;
};

export async function migrate(db: SQLiteDatabase) {
  await db.execAsync(`
    PRAGMA journal_mode = WAL;
    CREATE TABLE IF NOT EXISTS notes (
      id TEXT PRIMARY KEY,
      text TEXT NOT NULL,
      deleted INTEGER NOT NULL DEFAULT 0,
      -- The last server version this device knows about. 0 means never uploaded.
      version INTEGER NOT NULL DEFAULT 0
    );
  `);
}

const listeners = new Set<() => void>();

export function onChange(listener: () => void) {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}

export function notifyChange() {
  for (const listener of listeners) listener();
}

export function listNotes(db: SQLiteDatabase) {
  return db.getAllAsync<Note>('SELECT * FROM notes WHERE deleted = 0 ORDER BY rowid DESC');
}

export async function addNote(db: SQLiteDatabase, text: string) {
  await db.runAsync('INSERT INTO notes (id, text) VALUES (?, ?)', Crypto.randomUUID(), text);
  notifyChange();
}
```

The `type` block describes a row. TypeScript erases it after checking your code, so unlike `Codable`, nothing validates the row at runtime. SQLite has no Boolean, so `deleted` is `0` or `1`.

The phone makes the ID, because a note written on a plane can’t wait for the server to hand one out.

`onChange` is a tiny `NotificationCenter`. A screen registers a closure and gets back another one that unregisters it. Sync will change the database behind the screen’s back, and this is how the screen hears about it.

Replace everything in `src/app/_layout.tsx`.

```tsx
import { Stack } from 'expo-router';
import { SQLiteProvider } from 'expo-sqlite';

import { migrate } from '@/database';

export default function RootLayout() {
  return (
    <SQLiteProvider databaseName="notes.db" onInit={migrate}>
      <Stack>
        <Stack.Screen name="index" options={{ title: 'Notes', headerTransparent: false }} />
      </Stack>
    </SQLiteProvider>
  );
}
```

`SQLiteProvider` opens the database, runs `migrate`, and hands the connection to every screen inside it, much like `.environment` in SwiftUI.

Replace everything in `src/app/index.tsx`.

```tsx
import { useSQLiteContext } from 'expo-sqlite';
import { useEffect, useRef, useState } from 'react';
import {
  FlatList,
  StyleSheet,
  Text,
  TextInput,
  View,
  type TextInputInstance,
} from 'react-native';

import { addNote, listNotes, onChange, type Note } from '@/database';

export default function NotesScreen() {
  const db = useSQLiteContext();
  const [notes, setNotes] = useState<Note[]>([]);
  const input = useRef<TextInputInstance>(null);

  useEffect(() => {
    async function refresh() {
      setNotes(await listNotes(db));
    }
    refresh();
    return onChange(refresh);
  }, [db]);

  async function handleAdd(value: string) {
    const trimmed = value.trim();
    if (trimmed === '') return;
    await addNote(db, trimmed);
    input.current?.clear(); // Only once the note is safe.
  }

  return (
    <View style={styles.screen}>
      <TextInput
        accessibilityLabel="New note"
        onSubmitEditing={(event) => handleAdd(event.nativeEvent.text)}
        placeholder="Write a note"
        placeholderTextColor="#5f6b7a"
        ref={input}
        returnKeyType="done"
        submitBehavior="submit"
        style={styles.input}
      />
      <FlatList
        data={notes}
        keyboardShouldPersistTaps="handled"
        keyExtractor={(note) => note.id}
        renderItem={({ item }) => (
          <View style={styles.row}>
            <Text style={styles.text}>{item.text}</Text>
          </View>
        )}
        ListEmptyComponent={<Text style={styles.status}>No notes yet.</Text>}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: '#f2f5f9' },
  input: {
    margin: 16,
    padding: 14,
    borderRadius: 12,
    fontSize: 17,
    color: '#1c2733',
    backgroundColor: 'white',
  },
  status: { marginHorizontal: 16, marginBottom: 16, textAlign: 'center', color: '#5f6b7a' },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    padding: 18,
    borderBottomWidth: 1,
    borderBottomColor: '#e3e8ee',
    backgroundColor: 'white',
  },
  text: { flex: 1, fontSize: 17, color: '#1c2733' },
  pending: { fontSize: 13, color: '#8a5a00' },
  conflict: { fontSize: 13, fontWeight: '600', color: '#b3261e' },
});
```

Start the app from a third terminal tab, then press <kbd>i</kbd> to open the simulator.

```bash
npx expo start
```

Add a note. It appears in the list, and the server log stays quiet. Press <kbd>r</kbd> in the Expo terminal to reload, and the note is still there.

The effect loads the list once and then after every change. React calls the closure it returns when the screen goes away, the way you’d cancel a Combine subscription. The screen reads only from SQLite and never waits for the network, and that stays true to the end.

`useRef` holds on to the native text field between renders, so `handleAdd` can clear it.

### 3. Write the change and its outbox entry together

The **outbox** is the list of changes the server hasn’t confirmed yet. If the app died after saving a note and before saving its outbox entry, the server would never hear about the edit. So both go in one transaction.

In `migrate`, add this table after the `);` that closes `notes`, still inside the backticks.

```sql
    CREATE TABLE IF NOT EXISTS outbox (
      -- AUTOINCREMENT never reuses a number, so seq is the order you made the changes in.
      seq INTEGER PRIMARY KEY AUTOINCREMENT,
      request_id TEXT NOT NULL,
      note_id TEXT NOT NULL,
      text TEXT NOT NULL,
      deleted INTEGER NOT NULL
    );
```

Below the `Note` type, add a type for a list row. The `&` combines two shapes into one.

```ts
export type NoteRow = Note & { pending: number };
```

Add these below `notifyChange`.

```ts
let lastWrite: Promise<void> = Promise.resolve();

function write(db: SQLiteDatabase, task: (txn: SQLiteDatabase) => Promise<void>) {
  const current = lastWrite.then(() => db.withExclusiveTransactionAsync(task)).then(notifyChange);
  // Swallow the error here only. The caller still gets it from current.
  lastWrite = current.catch(() => {});
  return current;
}

async function enqueue(txn: SQLiteDatabase, id: string, text: string, deleted: number) {
  await txn.runAsync(
    'INSERT INTO outbox (request_id, note_id, text, deleted) VALUES (?, ?, ?, ?)',
    Crypto.randomUUID(),
    id,
    text,
    deleted
  );
}
```

Then replace `listNotes` and `addNote`.

```ts
export function listNotes(db: SQLiteDatabase) {
  return db.getAllAsync<NoteRow>(`
    SELECT *, EXISTS (SELECT 1 FROM outbox WHERE note_id = notes.id) AS pending
    FROM notes
    WHERE deleted = 0
    ORDER BY rowid DESC
  `);
}

export function addNote(db: SQLiteDatabase, text: string) {
  const id = Crypto.randomUUID();
  return write(db, async (txn) => {
    await txn.runAsync('INSERT INTO notes (id, text) VALUES (?, ?)', id, text);
    await enqueue(txn, id, text, 0);
  });
}
```

`write` handles two hazards.

1. **Strangers in your transaction.** The method you’d probably reach for, `withTransactionAsync`, runs `BEGIN` on the shared connection. [Expo’s docs warn](https://docs.expo.dev/versions/v58.0.0/sdk/sqlite/#executing-queries-within-an-async-transaction) that any other query that runs before `COMMIT` joins in, and gets undone if you roll back. `withExclusiveTransactionAsync` opens a second connection and gives it to you as `txn`. Inside the closure, always use `txn`, never `db`.
2. **Two writers at once.** The loser gets a `database is locked` error. You’ll soon have a person typing and a sync running, so each call waits for `lastWrite`, then becomes the new `lastWrite`. Think of a serial `DispatchQueue` whose blocks are allowed to `await`.

In `src/app/index.tsx`, change `type Note` to `type NoteRow` in the import and `useState<Note[]>` to `useState<NoteRow[]>`. Then add the label below the `<Text style={styles.text}>` line.

```tsx
            {item.pending === 1 && <Text style={styles.pending}>Waiting</Text>}
```

`condition && <View />` is how JSX writes an `if` with no `else`. The `=== 1` is there on purpose. A bare `item.pending &&` would try to draw the number `0` outside a `<Text>`, which React Native doesn’t allow.

Save, and add a second note. It says **Waiting**. The first one doesn’t, because you made it before the outbox existed, and the server will never hear about it.

Now stop the app the hard way. Open the app switcher in the simulator, swipe Expo Go away, and open the project again. The second note still says **Waiting**.

## Send the changes

### 4. Push the outbox

Add these at the end of `src/database.ts`.

```ts
export type Change = {
  seq: number;
  request_id: string;
  note_id: string;
  text: string;
  deleted: number;
  base_version: number;
};

export function nextChange(db: SQLiteDatabase) {
  return db.getFirstAsync<Change>(`
    SELECT outbox.*, notes.version AS base_version
    FROM outbox JOIN notes ON notes.id = outbox.note_id
    ORDER BY seq LIMIT 1
  `);
}

export function confirmChange(db: SQLiteDatabase, change: Change, version: number) {
  return write(db, async (txn) => {
    // Leave text alone. You may have typed something newer during the request.
    await txn.runAsync('UPDATE notes SET version = ? WHERE id = ?', version, change.note_id);
    await txn.runAsync('DELETE FROM outbox WHERE seq = ?', change.seq);
  });
}
```

Create `src/sync.ts`.

```ts
import type { SQLiteDatabase } from 'expo-sqlite';

import { confirmChange, nextChange, notifyChange } from '@/database';

const API = 'http://localhost:8140';

export type SyncStatus = 'idle' | 'syncing' | 'offline';

let status: SyncStatus = 'idle';

export function getSyncStatus() {
  return status;
}

function setStatus(next: SyncStatus) {
  status = next;
  notifyChange();
}

async function push(db: SQLiteDatabase) {
  while (true) {
    const change = await nextChange(db);
    if (!change) return;

    const response = await fetch(`${API}/notes`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        requestId: change.request_id,
        id: change.note_id,
        baseVersion: change.base_version,
        text: change.text,
        deleted: change.deleted === 1,
      }),
      signal: AbortSignal.timeout(10_000), // Give up after 10 seconds.
    });

    if (!response.ok) throw new Error(`Server returned ${response.status}`);

    const { version } = (await response.json()) as { version: number };
    await confirmChange(db, change, version);
  }
}

export async function sync(db: SQLiteDatabase) {
  setStatus('syncing');
  try {
    await push(db);
    setStatus('idle');
  } catch {
    setStatus('offline');
  }
}
```

`SyncStatus` is a **union type**, which does the job of a small Swift enum. `as { version: number }` is a promise you make to the compiler about the JSON, and nothing checks it.

`fetch` throws when there’s no connection, but a 404 or 500 counts as a normal reply, as with `URLSession`. That’s why the `response.ok` check is there.

Now connect the screen. In `src/app/index.tsx`, add `Pressable` to the `react-native` import, and add this import at the end of the list.

```tsx
import { getSyncStatus, sync, type SyncStatus } from '@/sync';
```

Add the status next to the other state, below `notes`.

```tsx
  const [status, setStatus] = useState<SyncStatus>(getSyncStatus());
```

In `refresh`, copy the status before loading the notes.

```tsx {2}
    async function refresh() {
      setStatus(getSyncStatus());
      setNotes(await listNotes(db));
    }
```

At the end of `handleAdd`, start a sync without waiting for it.

```tsx
    sync(db);
```

Between the `TextInput` and the `FlatList`, show the status and make it a retry button.

```tsx
      <Pressable accessibilityRole="button" onPress={() => sync(db)}>
        <Text style={styles.status}>{statusText[status]}</Text>
      </Pressable>
```

Finally, put the wording above `const styles`. `Record` is a dictionary type that insists on an entry for every status.

```tsx
const statusText: Record<SyncStatus, string> = {
  idle: 'Up to date',
  syncing: 'Syncing…',
  offline: 'Can’t reach the server. Tap to retry.',
};
```

Tap **Up to date** to sync. The **Waiting** label goes away, and the server prints a line ending in `saved v1`. Add a note, and it’s sent right after it appears.

Now go offline. Press <kbd>Ctrl</kbd>+<kbd>C</kbd> in the server tab, then add `Buy milk`. It shows up at once with **Waiting**, and the status line turns into **Can’t reach the server**. Start the server again and tap the status line. The note is sent and the label disappears.

<aside class="note-callout" aria-label="Localhost on a phone">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>The simulator shares your Mac’s network, so <code>localhost</code> reaches the server. A real iPhone needs your Mac’s address on the local network instead, such as <code>http://192.168.1.20:8140</code>.</p>
  </div>
</aside>

### 5. Lose a reply on purpose

The nasty failure is when the server saves your write and the reply gets lost on the way back. To the phone that looks the same as a stopped server, so it has to send again, and that could save the note twice.

Tell the server to hang up on the next write after saving it.

```bash
curl -X POST http://localhost:8140/lose-next-reply
```

Add a note called `Call the bank`. The status says the server can’t be reached and the note says **Waiting**, yet the log says otherwise. Your ID and version will differ.

```text
POST /notes  e8a993ae  saved v4
             reply lost
```

Tap the status line to retry.

```text
POST /notes  e8a993ae  repeat
```

| Moment | Outbox on the phone | Server |
| --- | --- | --- |
| Reply lost | request `e8a993ae`, still Waiting | note at v4, reply saved under `e8a993ae` |
| Second try | same request ID | sends the saved reply again |
| Reply arrives | row deleted, note’s version set to 4 | note still at v4 |

The request ID was made once, with the edit, and stored in the outbox. A fresh ID for every attempt would make the retry look like a new write. A request that you can repeat without repeating its effect is called **idempotent**.

### 6. Allow one sync at a time

Tap the status line twice quickly and two syncs run at once. JavaScript runs your code on one thread, but every `await` lets other code in, like reentrancy in Swift actors.

Say the outbox holds two changes to one note. Sync A and sync B both pick up the first one. A gets v5 for it, then sends the second and gets v6. B’s reply to the first is the saved one, v5, and it arrives last. The phone now thinks the note is at v5, and your next edit gets refused for no good reason.

In `src/sync.ts`, add two flags below `let status`.

```ts
let running = false;
let runAgain = false;
```

Replace `sync`.

```ts
export async function sync(db: SQLiteDatabase) {
  if (running) {
    // The current run may already be past the push. Ask it for one more lap.
    runAgain = true;
    return;
  }
  running = true;
  setStatus('syncing');
  try {
    do {
      runAgain = false;
      await push(db);
    } while (runAgain);
    setStatus('idle');
  } catch {
    setStatus('offline');
  } finally {
    running = false;
  }
}
```

There’s no `await` between checking `running` and setting it, so nothing can slip in between them. That’s the whole lock. `runAgain` covers a note you add just as a run is finishing.

After you save, press <kbd>r</kbd> in the Expo terminal. Add a few notes as fast as you can. Every request ID in the server log should appear once, always as `saved`, never as `repeat`.

<aside class="note-callout note-callout--tip" aria-label="Reload after editing sync.ts">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
    <path d="M9 18h6m-5 4h4m-5-7c0-1-.5-1.7-1.4-2.5a6 6 0 1 1 8.8 0c-.9.8-1.4 1.5-1.4 2.5" />
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Tip</p>
    <p>Press <kbd>r</kbd> whenever you edit <code>sync.ts</code>. Fast Refresh runs the file again with fresh variables, but a run or timer from the old copy can still be going. The same goes for an <code>Access to closed resource</code> error right after a save. Old code was still using a database connection that Fast Refresh had closed.</p>
  </div>
</aside>

## Decide when to sync

### 7. Retry with backoff

Let a failed sync retry on its own, waiting longer after each failure so a struggling server isn’t hit nonstop.

Add these below `let runAgain`.

```ts
let failures = 0;
let retryTimer: ReturnType<typeof setTimeout> | undefined;
```

In `sync`, cancel any planned retry just below `running = true;`.

```ts
  clearTimeout(retryTimer);
```

Reset the count in the `try` block, just above `setStatus('idle');`.

```ts
    failures = 0;
```

Replace the `catch` block, and keep `finally` as it is.

```ts
  } catch {
    failures += 1;
    // 1s, 2s, 4s and so on, up to a minute.
    const wait = Math.min(1000 * 2 ** (failures - 1), 60_000);
    // Wait 50% to 100% of that, so a crowd of clients doesn't return in the same instant.
    retryTimer = setTimeout(() => sync(db), wait * (0.5 + Math.random() / 2));
    setStatus('offline');
  } finally {
```

`**` is “to the power of”, so the fourth failure gives `1000 * 2 ** 3`, or eight seconds. The seventh would be 64, and `Math.min` holds it at 60.

Press <kbd>r</kbd>, stop the server, and add a note. The status line flickers to **Syncing…** at growing intervals. Start the server and keep your hands off the simulator. The note goes out by itself within a minute.

### 8. Sync when the app returns or the network does

A JavaScript timer stops when iOS suspends the app, and it’s gone if the app is killed. So start a sync at the moments that matter too.

In `src/sync.ts`, add these imports at the top.

```ts
import NetInfo from '@react-native-community/netinfo';
import { AppState } from 'react-native';
```

Add this at the end of the file.

```ts
export function startSync(db: SQLiteDatabase) {
  const appState = AppState.addEventListener('change', (state) => {
    if (state === 'active') sync(db);
  });
  // NetInfo also calls this once right away, which covers app launch.
  const stopNetInfo = NetInfo.addEventListener((state) => {
    if (state.isConnected) sync(db);
  });

  return () => {
    appState.remove();
    stopNetInfo();
    clearTimeout(retryTimer);
  };
}
```

`AppState` is React Native’s `scenePhase`, and `NetInfo` is close to `NWPathMonitor`. Treat `NetInfo` as a hint. It knows whether the phone has a network, but not whether your server is up. Use it to decide when to try, and let `fetch` tell you if it worked.

In `src/app/_layout.tsx`, change the `expo-sqlite` import and add two more.

```tsx
import { SQLiteProvider, useSQLiteContext } from 'expo-sqlite';
import { useEffect } from 'react';
```

```tsx
import { startSync } from '@/sync';
```

Add a component above `RootLayout`, then put `<SyncRunner />` just inside `SQLiteProvider`, above `<Stack>`.

```tsx
function SyncRunner() {
  const db = useSQLiteContext();
  useEffect(() => startSync(db), [db]);
  return null;
}
```

It draws nothing. It’s a separate component because `useSQLiteContext` only works below the provider, and `RootLayout` is the one creating it.

Press <kbd>r</kbd>. Stop the server, add a note, and swipe the app away in the app switcher. Start the server and open the project again. The note goes out as the app launches, with no tap. For the foreground case, stop the server, add a note, go to the Home Screen, start the server, and come back.

## Bring changes down

### 9. Pull from a cursor

The phone only sends so far. To receive, it remembers the last server counter it has seen, called a **cursor**, and asks for anything newer.

In `migrate`, add a one-row table below `outbox`.

```sql
    CREATE TABLE IF NOT EXISTS sync_state (
      -- The CHECK keeps this table to a single row.
      id INTEGER PRIMARY KEY CHECK (id = 1),
      cursor INTEGER NOT NULL
    );
    INSERT OR IGNORE INTO sync_state (id, cursor) VALUES (1, 0);
```

Add this at the end of `src/database.ts`.

```ts
export type ServerNote = {
  id: string;
  text: string;
  deleted: boolean;
  version: number;
};

export async function getCursor(db: SQLiteDatabase) {
  const row = await db.getFirstAsync<{ cursor: number }>('SELECT cursor FROM sync_state');
  return row?.cursor ?? 0;
}

export function applyChanges(db: SQLiteDatabase, notes: ServerNote[], cursor: number) {
  return write(db, async (txn) => {
    for (const note of notes) {
      // Skip a note with unsent edits. Its push will be rejected and bring this copy back.
      const pending = await txn.getFirstAsync('SELECT 1 FROM outbox WHERE note_id = ?', note.id);
      if (pending) continue;

      await txn.runAsync(
        `INSERT INTO notes (id, text, deleted, version) VALUES (?, ?, ?, ?)
         ON CONFLICT (id) DO UPDATE SET
           text = excluded.text, deleted = excluded.deleted, version = excluded.version`,
        note.id,
        note.text,
        Number(note.deleted),
        note.version
      );
    }
    // Same transaction as the notes, so a crash can't skip any.
    await txn.runAsync('UPDATE sync_state SET cursor = ?', cursor);
  });
}
```

If the cursor moved to 9 and the app died before saving note 9, the phone would never ask for it again. Saving both together means a crash can only make it ask twice, which does no harm.

In `src/sync.ts`, replace the `@/database` import.

```ts
import {
  applyChanges,
  confirmChange,
  getCursor,
  nextChange,
  notifyChange,
  type ServerNote,
} from '@/database';
```

Add `pull` below `push`.

```ts
async function pull(db: SQLiteDatabase) {
  const since = await getCursor(db);
  const response = await fetch(`${API}/changes?since=${since}`, {
    signal: AbortSignal.timeout(10_000),
  });
  if (!response.ok) throw new Error(`Server returned ${response.status}`);

  const { notes, cursor } = (await response.json()) as { notes: ServerNote[]; cursor: number };
  await applyChanges(db, notes, cursor);
}
```

In `sync`, call it right after `await push(db);`.

```ts
      await pull(db);
```

You need a second device to pull from. `server/other-device.mjs` talks to the same server, and can add a note, or edit or delete the latest one. Press <kbd>r</kbd> in the Expo terminal, then write a note from the other device.

```bash
node server/other-device.mjs new "From the other device"
```

Tap the status line and the note appears. In the server log, `since=` grows as you go. The app also gets its own writes back in the next pull, which changes nothing.

The phone only finds out about a change at the next trigger. A real app might add a push notification that says “go sync”.

## Edit, delete, and disagree

### 10. Edit a note and leave a tombstone

If you remove a deleted note’s row, there’s nothing left to tell the server, and nothing for other devices to pull. So a delete is an edit that sets `deleted` to `1`. The row that stays behind is a **tombstone**.

Add these at the end of `src/database.ts`.

```ts
export function getNote(db: SQLiteDatabase, id: string) {
  return db.getFirstAsync<Note>('SELECT * FROM notes WHERE id = ?', id);
}

export function changeNote(db: SQLiteDatabase, opened: Note, text: string, deleted: number) {
  return write(db, async (txn) => {
    await txn.runAsync(
      'UPDATE notes SET text = ?, deleted = ? WHERE id = ?',
      text,
      deleted,
      opened.id
    );
    await enqueue(txn, opened.id, text, deleted);
  });
}
```

Create `src/app/note/[id].tsx`. The brackets make `id` part of the URL.

```tsx
import { useLocalSearchParams, useRouter } from 'expo-router';
import { useSQLiteContext } from 'expo-sqlite';
import { useEffect, useRef, useState } from 'react';
import { Button, StyleSheet, Text, TextInput, View } from 'react-native';

import { changeNote, getNote, type Note } from '@/database';
import { sync } from '@/sync';

export default function NoteScreen() {
  const db = useSQLiteContext();
  const router = useRouter();
  const { id } = useLocalSearchParams<{ id: string }>();
  const [note, setNote] = useState<Note | null>(null);
  const text = useRef(''); // What's in the field, for the Save button to read.

  useEffect(() => {
    async function load() {
      const loaded = await getNote(db, id);
      text.current = loaded?.text ?? '';
      setNote(loaded);
    }
    load();
  }, [db, id]);

  async function finish(change: Promise<void>) {
    await change;
    sync(db);
    router.back();
  }

  if (!note) return null;

  return (
    <View style={styles.screen}>
      <TextInput
        accessibilityLabel="Note text"
        defaultValue={note.text}
        multiline
        onChangeText={(value) => {
          text.current = value;
        }}
        style={styles.input}
      />
      <Button title="Save" onPress={() => finish(changeNote(db, note, text.current, 0))} />
      <Button
        color="#b3261e"
        title="Delete"
        onPress={() => finish(changeNote(db, note, note.text, 1))}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, gap: 12, padding: 16, backgroundColor: '#f2f5f9' },
  input: {
    minHeight: 120,
    padding: 14,
    borderRadius: 12,
    fontSize: 17,
    color: '#1c2733',
    backgroundColor: 'white',
  },
  label: { marginTop: 12, fontSize: 13, fontWeight: '600', color: '#5f6b7a' },
  copy: {
    padding: 14,
    borderRadius: 12,
    overflow: 'hidden',
    fontSize: 17,
    color: '#1c2733',
    backgroundColor: 'white',
  },
});
```

In `src/app/_layout.tsx`, add the screen below the `index` one.

```tsx
        <Stack.Screen name="note/[id]" options={{ title: 'Note', headerTransparent: false }} />
```

In `src/app/index.tsx`, import `Link`.

```tsx
import { Link } from 'expo-router';
```

Then replace `renderItem`.

```tsx
        renderItem={({ item }) => (
          <Link href={{ pathname: '/note/[id]', params: { id: item.id } }} asChild>
            <Pressable style={styles.row}>
              <Text style={styles.text}>{item.text}</Text>
              {item.pending === 1 && <Text style={styles.pending}>Waiting</Text>}
            </Pressable>
          </Link>
        )}
```

Stop the server. Add `Buy milk`, open it, change it to `Buy oat milk`, and save. The outbox now has two rows for one note. Start the server, and both go out in order.

| Sent | Base version | Server saves |
| --- | --- | --- |
| `Buy milk` | 0 | v12 |
| `Buy oat milk` | 12 | v13 |

The base version isn’t stored in the outbox. `nextChange` reads it from the note just before sending, so the second row picks up the version that the first one earned.

Now delete a note in the app, then look at the server’s copy. The note is still there with `"deleted":true`.

```bash
curl 'http://localhost:8140/changes?since=0'
```

Try it from the other side as well. Run `node server/other-device.mjs delete`, tap the status line, and the note leaves your list.

### 11. Keep both sides of a conflict

Two devices edit the same note at version 13. The first to arrive becomes v14. The second still says “based on 13”, so the server answers `409 Conflict` and sends its own copy along. Right now the app would retry that forever. Instead, keep both texts and let the person choose.

In `migrate`, add a table below `sync_state`’s `INSERT` line.

```sql
    CREATE TABLE IF NOT EXISTS conflicts (
      note_id TEXT PRIMARY KEY,
      text TEXT NOT NULL,
      deleted INTEGER NOT NULL,
      version INTEGER NOT NULL
    );
```

Your text stays in `notes`, and the server’s goes in `conflicts`. Add these at the end of `src/database.ts`.

```ts
async function saveConflict(txn: SQLiteDatabase, theirs: Note | ServerNote) {
  await txn.runAsync(
    'INSERT OR REPLACE INTO conflicts (note_id, text, deleted, version) VALUES (?, ?, ?, ?)',
    theirs.id,
    theirs.text,
    Number(theirs.deleted),
    theirs.version
  );
}

export function rejectChange(db: SQLiteDatabase, theirs: ServerNote) {
  return write(db, async (txn) => {
    await saveConflict(txn, theirs);
    // Later edits to this note were built on the same stale version, so they go too.
    // Your latest text is still in notes.
    await txn.runAsync('DELETE FROM outbox WHERE note_id = ?', theirs.id);
  });
}

type Conflict = Omit<ServerNote, 'id' | 'deleted'> & { deleted: number };

export function getConflict(db: SQLiteDatabase, id: string) {
  return db.getFirstAsync<Conflict>('SELECT * FROM conflicts WHERE note_id = ?', id);
}

export function resolveConflict(db: SQLiteDatabase, id: string, keep: 'mine' | 'theirs') {
  return write(db, async (txn) => {
    const mine = await txn.getFirstAsync<Note>('SELECT * FROM notes WHERE id = ?', id);
    const theirs = await txn.getFirstAsync<Conflict>(
      'SELECT * FROM conflicts WHERE note_id = ?',
      id
    );
    if (!mine || !theirs) return;

    const winner = keep === 'mine' ? mine : theirs;
    await txn.runAsync(
      'UPDATE notes SET text = ?, deleted = ?, version = ? WHERE id = ?',
      winner.text,
      winner.deleted,
      // Both choices start from the server's version, so the next write isn't stale.
      theirs.version,
      id
    );
    await txn.runAsync('DELETE FROM conflicts WHERE note_id = ?', id);
    if (keep === 'mine') await enqueue(txn, id, mine.text, mine.deleted);
  });
}
```

In `src/sync.ts`, add `rejectChange` to the `@/database` import, below `notifyChange`. In `push`, handle the 409 just above `if (!response.ok)`.

```ts
    if (response.status === 409) {
      const { note } = (await response.json()) as { note: ServerNote };
      await rejectChange(db, note);
      continue;
    }
```

`continue` moves on to the next outbox row, so one disputed note doesn’t block the rest.

A note can change again on the server while you’re deciding. In `applyChanges`, refresh the saved copy. Add this as the first thing in the `for` loop, above the comment about unsent edits.

```ts
      const conflict = await txn.getFirstAsync('SELECT 1 FROM conflicts WHERE note_id = ?', note.id);
      if (conflict) {
        await saveConflict(txn, note);
        continue;
      }
```

There’s one more way to lose text. A pull brings v14 while you’re still editing v13. You save, the phone says “based on 14”, and the server accepts it, wiping out an edit you never saw. So `changeNote` has to check that the note is still the one you opened. Replace it.

```ts
// opened is the note as it was when the editor loaded it.
export function changeNote(db: SQLiteDatabase, opened: Note, text: string, deleted: number) {
  return write(db, async (txn) => {
    const stored = await txn.getFirstAsync<Note>('SELECT * FROM notes WHERE id = ?', opened.id);
    if (!stored) return;

    await txn.runAsync(
      'UPDATE notes SET text = ?, deleted = ? WHERE id = ?',
      text,
      deleted,
      opened.id
    );
    if (stored.text !== opened.text || stored.deleted !== opened.deleted) {
      // A pull replaced the note while the editor was open. Keep both copies.
      await saveConflict(txn, stored);
    } else {
      await enqueue(txn, opened.id, text, deleted);
    }
  });
}
```

Now show it. In `src/database.ts`, replace the `NoteRow` type and `listNotes`.

```ts
export type NoteRow = Note & { pending: number; conflict: number };
```

```ts
export function listNotes(db: SQLiteDatabase) {
  return db.getAllAsync<NoteRow>(`
    SELECT *,
      EXISTS (SELECT 1 FROM outbox WHERE note_id = notes.id) AS pending,
      EXISTS (SELECT 1 FROM conflicts WHERE note_id = notes.id) AS conflict
    FROM notes
    -- A note you deleted comes back into view if its delete was rejected.
    WHERE deleted = 0 OR conflict = 1
    ORDER BY rowid DESC
  `);
}
```

In `src/app/index.tsx`, replace the `item.pending` line. `a ? b : c` works as it does in Swift.

```tsx
              {item.conflict === 1 ? (
                <Text style={styles.conflict}>Conflict</Text>
              ) : (
                item.pending === 1 && <Text style={styles.pending}>Waiting</Text>
              )}
```

In `src/app/note/[id].tsx`, replace the `@/database` import.

```tsx
import { changeNote, getConflict, getNote, resolveConflict, type Note } from '@/database';
```

Add state for the server’s copy below `note`. `Awaited<ReturnType<…>>` means “whatever `getConflict` gives you after `await`”, which saves writing that type again.

```tsx
  const [theirs, setTheirs] = useState<Awaited<ReturnType<typeof getConflict>>>(null);
```

In `load`, fetch it just above `text.current = …`.

```tsx
      setTheirs(await getConflict(db, id));
```

Then add the choice below `if (!note) return null;`.

```tsx
  if (theirs) {
    return (
      <View style={styles.screen}>
        <Text style={styles.label}>On this device</Text>
        <Text style={styles.copy}>{note.deleted ? 'Deleted' : note.text}</Text>
        <Button title="Keep mine" onPress={() => finish(resolveConflict(db, id, 'mine'))} />
        <Text style={styles.label}>On the server</Text>
        <Text style={styles.copy}>{theirs.deleted ? 'Deleted' : theirs.text}</Text>
        <Button title="Use theirs" onPress={() => finish(resolveConflict(db, id, 'theirs'))} />
      </View>
    );
  }
```

Press <kbd>r</kbd>. Add a note called `Dinner at 7` and let it sync. Then change it on the other device, and don’t sync yet.

```bash
node server/other-device.mjs edit "Dinner at 8"
```

In the app, open the note, change it to `Dinner at 7:30`, and save. The server log says `conflict`, and the note shows a red **Conflict** label. Open it.

![The note screen with Dinner at 7:30 on this device above a Keep mine button, and Dinner at 8 on the server above a Use theirs button](/images/react-native/sync-conflict.png)

Tap **Keep mine**. Here’s the trace, using version numbers from a fresh server:

| Moment | Phone’s version | Sent | Server |
| --- | --- | --- | --- |
| Synced | 1 | | `Dinner at 7`, v1 |
| Other device edits | 1 | | `Dinner at 8`, v2 |
| You save `Dinner at 7:30` | 1 | base 1 | 409 with its copy, still v2 |
| Keep mine | 2 | base 2, new request ID | `Dinner at 7:30`, v3 |

**Keep mine** writes over the server’s text, but a person has seen it first. **Use theirs** sends nothing.

## Finished code

<a href="/downloads/react-native/sync.zip" download>Download the finished Sync project</a> and compare it with yours. Run `npm install` before you start it, and run `node server/index.mjs` in another tab.

A production sync engine would also sign people in, send large pulls in pages, set aside a change the server refuses for good so it doesn’t block the queue, and clear out old tombstones and saved replies.

Next, [build Nudge](/notes/react-native-nudge/), a reminders app with notifications, deep links, and background work.

## Try it yourself

1. **Make retries unsafe.** In `push`, change `requestId: change.request_id` to `requestId: String(Math.random())`. Run the lost-reply experiment from Step 5 and predict what the server says on the second try, which now comes by itself. The version check still catches the repeat, but it reports a conflict between two identical texts. Put the line back.
2. **Skip the version check.** In `server/index.mjs`, change the `if (baseVersion !== …)` condition to `if (false)` and restart the server. Repeat the `Dinner at 7` conflict. Whose edit survives, and does either person find out? Restore the condition and restart.
3. **Agree without asking.** Delete the same note on both devices and you’ll get a conflict where both sides say `Deleted`. In `rejectChange`, read the local note first. If both copies are deleted, or both have the same text, update `notes.version` and skip `saveConflict`.
4. **Count what’s waiting.** Change the offline message so it includes how many notes are pending. You already have `notes` on the screen, so `filter` can count them without a new query.
