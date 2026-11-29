---
title: Build your first PICO-8 platformer
description: Make a tiny platformer and learn how game loops, jumping, collisions, and win states work.
tags: [Tutorial, Game development, PICO-8, Lua]
---

You’ll make **Pixel Peak**, a small game where a yellow square jumps up to a pink flag. You’ll start with one square and add one piece of the game at a time. You can compare your work with the [finished code](#finished-code) if you get stuck.

![Pixel Peak in PICO-8. A yellow square starts on the bottom-left ledge, and a pink flag sits on the highest ledge.](/images/pico-8-platformer/pixel-peak.png)

## See the game loop

### 1. Draw a square

You’ll need a keyboard and PICO-8 on your desktop or in your browser. You can start without knowing Lua. The code draws every shape for you. [Free PICO-8 Education Edition](https://www.pico-8-edu.com/)

Start with an empty **cart**, PICO-8’s name for your game. If you have another cart open, save your work first. On the desktop, go to the command prompt (the screen where you type commands), type `reboot`, and press <kbd>Enter</kbd>. In Education Edition, open a fresh session at [pico-8-edu.com](https://www.pico-8-edu.com/).

From the prompt, press <kbd>Esc</kbd> to open the code editor and paste the block below. Press <span class="key-chord"><kbd>Ctrl</kbd><span class="key-chord-join">+</span><kbd>R</kbd></span> to run the cart. To get back to the editor, press <kbd>Esc</kbd> to stop the game, then <kbd>Esc</kbd> again to open your code. Use the same cart for every step.

If your browser takes over the shortcut, press <kbd>Esc</kbd> from the editor to return to the prompt, type `run`, and press <kbd>Enter</kbd>.

The **Copy** button copies the whole code block. When a step asks you to add only the highlighted lines, select just those lines. The spaces at the start of a line are indentation. Lua uses `end` to close blocks, and indentation helps you see which lines belong inside each one.

```lua
function _init()
  -- x and y mark the top-left corner of the 8x8 square.
  player={x=8,y=104,w=8,h=8}
end

function _update()
end

function _draw()
  -- Clear the last frame with palette color 1 (dark blue).
  cls(1)
  draw_player()
end

function draw_player()
  rectfill(
    player.x,player.y,
    -- rectfill includes the last pixel. Color 10 is yellow.
    player.x+player.w-1,player.y+player.h-1,10
  )
end
```

You should see a yellow square near the bottom-left corner. Its position comes from the `player` table, which holds the square’s top-left corner and its size. On PICO-8’s 128×128 screen, `(0,0)` is at the top left. The farther right you go, the bigger `x` gets. The farther down you go, the bigger `y` gets.

`cls(1)` fills the screen with dark blue, and `rectfill()` draws the square in yellow, palette color `10`. That `-1` in the drawing code is there because `rectfill()` includes the last pixel. Count from `x=8` through `x=15` and you get eight pixels.

### 2. Watch one update at a time

Find the empty `_update()` between `_init()` and `_draw()`. Add the two highlighted lines between `function _update()` and its `end`.

```lua {2-3}
function _update()
  -- Move right by one pixel each tick.
  player.x=player.x+1
end
```

Run the cart and watch the square slide right until it leaves the screen. Run it again and it starts back at `x=8`. PICO-8 calls `_init()` once at the start, then updates and draws the game over and over. That repeating part is the **game loop**.

| Function | When PICO-8 calls it | What it does here |
| --- | --- | --- |
| `_init()` | Once when you run the cartridge | Starts the player at `x=8`. |
| `_update()` | 30 times per second in this game | Changes the stored position by one pixel each time. One update is often called a **tick**. |
| `_draw()` | Once for each visible frame, usually 30 times per second | Clears the old picture and draws the square using the latest position. |

Take the first two ticks. The first updates `x` from `8` to `9`, and the next takes it from `9` to `10`. Each time PICO-8 draws the square, it uses the position you’ve stored. One pixel per tick adds up to 30 pixels in a second.

<aside class="note-callout" aria-label="Game loop timing">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="10"/>
    <path d="M12 16v-4m0-4h.01"/>
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Good to know</p>
    <p>On a slow frame, PICO-8 can call <code>_update()</code> twice before it calls <code>_draw()</code>. Keep movement in <code>_update()</code> and use <code>_draw()</code> to show where everything is. That way the game can keep moving even if it draws fewer frames. <a href="https://www.lexaloffle.com/dl/docs/pico-8_manual.html">PICO-8 manual, program structure</a></p>
  </div>
</aside>

### 3. Let the arrow keys steer

#### A. Read the arrow keys

Paste this new function after the last `end` in your cart. If you run the cart now, the square still slides on its own. You’ll tell `_update()` to use the new function in the next edit.

```lua
function move_horizontal()
  -- Start each tick with no sideways movement.
  local dx=0
  -- Button 0 is Left. Move 1.5 pixels per tick while held.
  if btn(0) then
    dx=dx-1.5
  end
  -- Button 1 is Right.
  if btn(1) then
    dx=dx+1.5
  end

  -- mid picks the middle value, keeping the whole square on screen.
  player.x=mid(0,player.x+dx,128-player.w)
end
```

Each tick starts with `dx=0`. That’s how far the square will move sideways this tick. `btn(0)` checks <kbd>Left</kbd> and subtracts `1.5` from `dx` if it’s held. `btn(1)` checks <kbd>Right</kbd> and adds `1.5`. Then the last line uses `dx` to set the new position.

#### B. Use the keys each tick

Replace the whole `_update()` from Step 2 with this version. That removes the line that moves the square on its own.

```lua
function _update()
  move_horizontal()
end
```

Run the cart. The square should wait for you to press an arrow key. Hold <kbd>Right</kbd>, let go, then try <kbd>Left</kbd>. The square moves while you hold a key and stops when you let go. With <kbd>Right</kbd> held, the first update takes `x` from `8` to `9.5`.

Keep holding an arrow key at the edge of the screen. The square stays visible because `mid()` picks the middle of three numbers. If the next position would be `121`, the middle of `0`, `121`, and `120` is `120`. That leaves room for all eight pixels of the square.

## Make the player jump

### 4. Give the player a floor

#### A. Draw the floor

First, draw the floor. In `_draw()`, add the `rectfill()` line shown below between `cls(1)` and `draw_player()`.

```lua {3}
function _draw()
  cls(1)
  rectfill(0,112,127,115,11) -- Includes row 115. Color 11 is green.
  draw_player()
end
```

Run the cart. The green strip covers the screen from `x=0` to `x=127`, with its top at `y=112`. The square fills eight rows from `y=104` through `y=111`. Its bottom edge is at `y=112`, where the first green row starts. So far, the strip is just a picture. In the next step, we’ll add the rule that stops the square when it falls onto the floor.

#### B. Write the reset function

Put the player’s starting values in one place so you can use them again after a fall. Paste this function at the end of your code, after all the other functions. The cart still uses the old starting values until you call `reset_player()`.

```lua
function reset_player()
  -- vy is vertical velocity in pixels per tick.
  -- The feet start at y=112 (104+8), so the square starts grounded.
  player={x=8,y=104,w=8,h=8,vy=0,grounded=true}
end
```

#### C. Use the reset function at the start

Replace your existing `_init()` with this version. PICO-8 calls `_init()` when you run the cart, and `reset_player()` fills in the player table.

```lua
function _init()
  reset_player()
end
```

Run the cart again. The square should appear in the same spot. The table now also records whether the square is on the floor (`grounded=true`) and how fast it’s moving up or down (`vy=0` at the start).

### 5. Make the player fall and land

#### A. Write the rules for falling and landing

Paste this function after the last `end` in your cart. It does two jobs. It moves the square down and checks whether the floor should stop it. The cart behaves as before until you call the function.

```lua
function move_vertical()
  -- Gravity increases downward velocity by 0.25 each tick.
  player.vy=player.vy+0.25
  player.y=player.y+player.vy
  player.grounded=false

  -- The flat floor starts at y=112.
  local floor_y=112
  if player.y+player.h>=floor_y then
    -- Set the square's top so its feet sit on the floor.
    player.y=floor_y-player.h
    player.vy=0
    player.grounded=true
  end
end
```

Starting from rest in the air, the square would move down 0.25 pixels on the first tick, 0.5 on the next, then 0.75. Its **velocity** tells you how far and in which direction it moves each tick. Its **acceleration** is how much its velocity changes each tick. Here gravity adds 0.25.

#### B. Run those rules each tick

In `_update()`, add `move_vertical()` just below `move_horizontal()`. Keep the sideways move first so the landing check can use the square’s new `x` when we add ledges.

```lua {3}
function _update()
  move_horizontal()
  move_vertical()
end
```

Run the cart and hold an arrow key. The square should still slide along the floor. At the start of each tick its feet are at `112`. Gravity moves them to `112.25`, so the floor check puts the square’s top back at `112-8=104`, sets `vy` to zero, and marks it as grounded. The game fixes the position before drawing it.

To see the fall, change `y=104` to `y=72` in `reset_player()` and run the cart again. The square should drop from higher up and stop on the floor. Put `y=104` back before Step 6 so the square starts on the floor.

### 6. Jump when X is pressed

#### A. Remember whether X was held

In `_init()`, add the highlighted line just before `reset_player()`. The new value starts at `false` each time you run the cart. Pressing <kbd>X</kbd> still does nothing until the next edit.

```lua {2}
function _init()
  jump_held=false
  reset_player()
end
```

#### B. Jump on a fresh press

In `_update()`, put the highlighted lines before `move_horizontal()`. Keep both movement calls at the end.

```lua {2-11}
function _update()
  -- Button 5 is X.
  local x_down=btn(5)
  -- A fresh press means X was up last tick and is down now.
  local jump_pressed=x_down and not jump_held
  jump_held=x_down

  if jump_pressed and player.grounded then
    -- Start the jump upward. Smaller y values are higher on screen.
    player.vy=-4
  end

  move_horizontal()
  move_vertical()
end
```

On a fresh press, `x_down` is true and `jump_held` is still false. That makes `jump_pressed` true for this tick. Then `jump_held=x_down` saves the button for the next tick. Look for the spelling `jump_held` in both places.

Run the cart and press <kbd>X</kbd>. The square should jump and land. Hold <kbd>X</kbd> through the landing. The square waits until you let go and press again. If you tap <kbd>X</kbd> a second time in the air, the square keeps going along the same path because a jump can start only on the floor.

On the jump tick, `vy` goes to `-4` and gravity brings it to `-3.75`. A negative `vy` moves the square up because smaller `y` values are higher on the screen. Gravity keeps adding to `vy` until the square starts falling.

## Build the ledges

### 7. Draw the level

#### A. List the ledges

Give the square somewhere to jump. In `_init()`, put the highlighted list between `jump_held=false` and `reset_player()`. Your cart should have just one `_init()`, like the one shown here.

```lua {3-9}
function _init()
  jump_held=false
  -- Each ledge has a left edge (x), top (y), and width (w).
  ledges={
    {x=0,y=112,w=32},
    {x=38,y=96,w=28},
    {x=74,y=80,w=26},
    {x=105,y=64,w=23}
  }
  reset_player()
end
```

The first ledge starts at the left edge of the screen and sits at the same height as the old floor. The second starts at `x=38` and sits at `y=96`, which is 16 pixels higher. When you run the cart now, you’ll still see the old green strip because `_draw()` hasn’t used the list yet.

#### B. Write the ledge drawing function

Paste this function after the last `end` in your cart. It will draw each ledge once you call it in the next edit. The old green strip still shows for now.

```lua
function draw_ledges()
  for ledge in all(ledges) do
    rectfill(
      -- y through y+3 gives four rows. Color 11 is green.
      ledge.x,ledge.y,ledge.x+ledge.w-1,ledge.y+3,11
    )
  end
end
```

`all(ledges)` goes through the list one ledge at a time. For the first entry, the last pixel across is `0+32-1=31` and the last pixel down is `112+3=115`. Since `rectfill()` includes both endpoints, that draws 32 green pixels across and four rows down. The same calculation puts the second ledge at columns `38` through `65` and rows `96` through `99`.

#### C. Draw the ledges each frame

In `_draw()`, replace `rectfill(0,112,127,115,11)` with the highlighted call to `draw_ledges()`. Keep the clear and player-drawing lines.

```lua {4}
function _draw()
  -- Clear the last frame with palette color 1 (dark blue).
  cls(1)
  draw_ledges()
  draw_player()
end
```

Run the cart. You should see four green ledges with gaps between them. Hold <kbd>Right</kbd> until the square is completely off the first ledge. It keeps sliding across empty space. `_draw()` now shows gaps, but `move_vertical()` still uses the old floor at `y=112`.

### 8. Land on a ledge

To land, the square has to be over the ledge and reach its top on the way down. In the diagram, the feet go from `y=93` to `y=97` in one tick. They cross the ledge’s top at `y=96`, so the game puts the feet at `y=96`. You’ll put this check to work in part E. Until then, the old floor still catches the square.

![During a fall, the square’s feet move from y=93 to y=97. That crosses the ledge top at y=96, where the game puts the feet.](/images/pico-8-platformer/ledge-landing.png)

#### A. Remember the feet before the move

In `move_vertical()`, insert the highlighted lines at the top of the function, before gravity or movement changes the player table. Keep the rest of the function, including the old floor check.

```lua {2-3}
function move_vertical()
  -- Save the feet before movement so we can check what they crossed.
  local old_feet=player.y+player.h
  -- Gravity increases downward velocity by 0.25 each tick.
  player.vy=player.vy+0.25
  player.y=player.y+player.vy
  player.grounded=false

  -- The flat floor starts at y=112.
  local floor_y=112
  if player.y+player.h>=floor_y then
    -- Set the square's top so its feet sit on the floor.
    player.y=floor_y-player.h
    player.vy=0
    player.grounded=true
  end
end
```

In the diagram, the square starts the tick with its top at `y=85`. Add its height of 8 and `old_feet` stores `93`. After falling four pixels, its top is at `y=89` and its feet are at `97`. The saved value stays `93` even as `player.y` changes. `local` keeps that copy inside the current call to `move_vertical()`.

Run the cart and try the gap again. The square still slides across it. You’ve saved the feet’s position, but the landing rule still uses `floor_y` from the floor you drew in Step 4.

#### B. Find ledges that share horizontal space

Next, look for a ledge that shares some horizontal space with the square. Paste this new function at the end of your code. Leave `move_vertical()` as it is for now.

```lua
function find_landing(old_feet)
  for ledge in all(ledges) do
    -- Each shape's left edge must be before the other's right edge.
    local over_ledge=player.x<ledge.x+ledge.w
      and player.x+player.w>ledge.x
    if over_ledge then
      return ledge
    end
  end
end
```

`all(ledges)` checks the ledges in the order you listed them. For the square to overlap a ledge sideways, the square’s left edge has to be before the ledge’s right edge, and its right edge has to reach past the ledge’s left edge. An edge that just touches gives you zero overlap.

Trace it with the square at `x=32`. Its left edge lines up with the first ledge’s right edge at `x=32`, so `32<32` is false. The second ledge begins at `x=38`, and the square’s right edge is at `x=40`. The square’s left edge is before the second ledge’s right edge at `x=66`, and its right edge reaches past `x=38`. Both comparisons pass, so `return ledge` hands back the second ledge.

The helper can now find a ledge at the right `x` even if the square is below it. Part D will use `old_feet` to tell whether it crossed the top. If you run the cart now, it still uses the old floor because nothing calls `find_landing()` yet.

#### C. Skip checks while rising

The square should be able to jump up through a ledge and land on top. Inside `find_landing()`, add this block between `function find_landing(old_feet)` and `for ledge in all(ledges) do`. The `end` in this block closes the new `if`. Keep the rest of the function below the block.

```lua
  -- Let the square pass through the underside of a one-way ledge.
  if player.vy<0 then
    return
  end
  local new_feet=player.y+player.h
```

When `vy` is negative, the square is moving up, so `return` leaves without picking a ledge. That lets it pass through the underside of a **one-way platform**. When the square is still or moving down, the function reads `new_feet` from the square’s new position. The cart still plays as before because it hasn’t called this helper yet.

#### D. Check whether the feet crossed the ledge

In `find_landing()`, replace just `if over_ledge then` with the highlighted lines below. The line immediately after them is still `return ledge`.

```lua {11-14}
function find_landing(old_feet)
  -- Let the square pass through the underside of a one-way ledge.
  if player.vy<0 then
    return
  end
  local new_feet=player.y+player.h
  for ledge in all(ledges) do
    -- Each shape's left edge must be before the other's right edge.
    local over_ledge=player.x<ledge.x+ledge.w
      and player.x+player.w>ledge.x
    -- Land if the feet cross the top of a ledge we're over.
    -- Including equality keeps the square grounded when it's already there.
    if over_ledge and old_feet<=ledge.y
      and new_feet>=ledge.y then
      return ledge
    end
  end
end
```

Try the numbers from the diagram. The ledge is at `y=96`. Feet that move from `93` to `97` cross it. Now try `97` to `99`. Both heights are already below the ledge, so there’s nothing to land on.

Both checks use `ledge.y` because you’re comparing heights. `old_feet<=ledge.y` checks that the feet were at or above the ledge. `new_feet>=ledge.y` checks that they reached or passed it. You’ve finished the helper. Next, you’ll make the cart use it.

#### E. Use the new check in the game

Now let the ledges catch the square. In `move_vertical()`, remove the old floor code starting at the comment above `local floor_y=112` and ending at the `end` that closes `if player.y+player.h>=floor_y then`. Put the highlighted lines in its place. You should still have one final `end` for `move_vertical()`.

```lua {9-15}
function move_vertical()
  -- Save the feet before movement so we can check what they crossed.
  local old_feet=player.y+player.h
  -- Gravity increases downward velocity by 0.25 each tick.
  player.vy=player.vy+0.25
  player.y=player.y+player.vy
  player.grounded=false

  local ledge=find_landing(old_feet)
  if ledge then
    -- Set the square's top so its feet sit right on the ledge.
    player.y=ledge.y-player.h
    player.vy=0
    player.grounded=true
  end
end
```

After moving the square, `find_landing(old_feet)` gets the feet’s saved height from `move_vertical()`. If the feet started at `y=93`, the function receives `93` and uses it as `old_feet` while it looks for a ledge the square crossed. If it finds one, move the square up so its feet sit right on top, then set `vy` to zero. Setting `grounded` back to `true` means the next press of <kbd>X</kbd> can start another jump.

Run the cart. Try the first jump from about halfway across the bottom ledge. Press <kbd>X</kbd> while holding <kbd>Right</kbd>. When you’re over the next ledge, let go of <kbd>Right</kbd> and watch the square land. If you walk straight off the bottom ledge, it should fall through the gap now.

<aside class="note-callout note-callout--tip" aria-label="Restart a missed jump">
  <svg class="note-callout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
    <path d="M9 18h6m-5 4h4m-5-7c0-1-.5-1.7-1.4-2.5a6 6 0 1 1 8.8 0c-.9.8-1.4 1.5-1.4 2.5" />
  </svg>
  <div class="note-callout-content">
    <p class="note-callout-label">Tip</p>
    <p>If you miss, press <span class="key-chord"><kbd>Ctrl</kbd><span class="key-chord-join">+</span><kbd>R</kbd></span> to rerun the cart and get back to the first ledge.</p>
  </div>
</aside>

### 9. Restart after a fall

Give yourself another shot when you miss a jump. In `move_vertical()`, find the `end` just below `player.grounded=true`. That one closes `if ledge then`. Add this block between that `end` and the final `end` of `move_vertical()`. The new check runs even when there’s no ledge under the square.

```lua
  -- Once the square's top is off screen, the whole square is gone.
  if player.y>=128 then
    reset_player()
  end
```

Run the cart and walk off the first ledge without jumping. Let go of <kbd>Right</kbd> as soon as the whole square clears the ledge. Watch it fall off-screen and pop back to where it started. At `player.y=128`, even the top of the square is below the screen, so `reset_player()` puts it back at the start with zero vertical speed.

## Give the game a goal

### 10. Draw the flag

#### A. Give the flag a position

In `_init()`, find the `}` that closes the ledge list. Add this block between that `}` and `reset_player()`.

```lua
  -- The flag's base at 54+10 lines up with the top ledge at y=64.
  flag={x=116,y=54,w=8,h=10}
```

The flag starts at `(116,54)` and its box is 8 pixels wide and 10 pixels tall. Its bottom edge is at `54+10=64`, which is the height of the top ledge. Running the cart still shows only the ledges and the square. You haven’t drawn the flag yet.

#### B. Write the drawing function

Paste this function after the last `end` in your cart. It’s ready to draw when you call it in the next edit.

```lua
function draw_flag()
  -- Draw the pole in white (7) and the cloth in pink (14).
  line(flag.x,flag.y,flag.x,flag.y+flag.h-1,7)
  rectfill(flag.x+1,flag.y,flag.x+flag.w-1,flag.y+3,14)
end
```

The two ends of the white pole share the same `x`, so `line()` draws it straight down. Then `rectfill()` starts one pixel to the right of the pole and fills in the pink cloth.

#### C. Draw the flag each frame

In `_draw()`, put `draw_flag()` between `draw_ledges()` and `draw_player()`.

```lua {5}
function _draw()
  -- Clear the last frame with palette color 1 (dark blue).
  cls(1)
  draw_ledges()
  draw_flag()
  draw_player()
end
```

Run the cart and look for a small pink flag on the upper-right ledge. The square is drawn last, so it appears in front of the flag when they meet. Reaching the flag still has no effect on the game.

### 11. Detect a win

The flag’s **hitbox** is the box the game checks for a touch. Part of the square has to be inside it. The whole box counts, including the empty space under the pink cloth.

![A square directly below the flag shares its horizontal range but does not win. A square overlapping the flag’s hitbox horizontally and vertically wins.](/images/pico-8-platformer/flag-hitbox.png)

#### A. Check horizontal overlap

Start with the same sideways check you used for ledges. Paste this function after the last `end` in your cart.

```lua
function touching_flag()
  -- Check for sideways overlap with the flag's hitbox.
  return player.x<flag.x+flag.w
    and player.x+player.w>flag.x
end
```

Look at the first panel. The square’s left edge is before the flag’s right edge, and its right edge is past the flag’s left edge. This first version would say the square touched the flag. It only checks the `x` positions, so it doesn’t know the square is below it. The cart still plays as before because nothing calls `touching_flag()` yet.

#### B. Add vertical overlap

In `touching_flag()`, add the highlighted lines after `and player.x+player.w>flag.x`, before the function’s `end`. The `and` lines all belong to the same `return` check.

```lua {5-7}
function touching_flag()
  -- Check for sideways overlap with the flag's hitbox.
  return player.x<flag.x+flag.w
    and player.x+player.w>flag.x
    -- Also check vertical overlap. Touching edges give no overlap.
    and player.y<flag.y+flag.h
    and player.y+player.h>flag.y
end
```

Trace the first panel again. The square’s top is below the flag’s bottom, so the first new comparison fails. If the square jumped clear over the flag, the other comparison would fail because its bottom would be above the flag’s top.

All four comparisons have to pass, so only the square in the second panel would win. Just touching at the edges gives the shapes no shared area. Running the cart will still look the same until you call the helper.

#### C. Give the game a place to remember the win

The game needs to remember if you’re still playing or if you’ve won. Those are its two **states**. In `_init()`, add `won=false` between the `flag={...}` line and `reset_player()`. That starts the game in the playing state. It still looks the same because you haven’t added the message yet.

#### D. Show the current state

Give each state its own message. In `_draw()`, add this block just after `draw_player()`, before the `end` for `_draw()`. Keep that final `end` beneath the block so it closes the function.

```lua
  if won then
    -- print takes text, x, y, and color. Color 7 is white.
    print("you made it!",4,4,7)
  else
    print("pixel peak",4,4,7)
    print("arrows move / x jumps",4,12,7)
  end
```

Run the cart and you should see the title with the controls underneath. Each `print()` takes the text, its `x` and `y` position, and its color. The controls sit lower because their `y` is bigger. Once `won` is true, `_draw()` will show “you made it!” instead.

#### E. Switch to the won state on contact

Now give the game a reason to show the win message. In `_update()`, add this block between `move_vertical()` and the final `end`. Keep both movement calls above the block.

```lua
  -- Check after movement and keep the win when the square moves away.
  if touching_flag() then
    won=true
  end
```

Run the cart and climb to the flag. Use the same jump as in Step 8E. Aim for the middle of each new ledge before letting go of <kbd>Right</kbd>, then hold it again for the next jump. When you touch the flag, look for “you made it!” The game checks after moving and landing. Walk away from the flag and the message should stay on screen because `won` is still true.

### 12. Freeze the win and let X restart

#### A. Freeze movement

Let the square stop when you win. In `_update()`, put this block between `jump_held=x_down` and `if jump_pressed and player.grounded then`. Keep the jump, movement, and flag checks below it.

```lua
  -- While won, skip the rest of the update so the square stays put.
  if won then
    return
  end
```

Run the cart, touch the flag, and try moving. This time the square stays put. Once `won` is true, `return` ends each update before movement. PICO-8 still draws the square and the win message.

#### B. Let X start a new run

Use a fresh press of <kbd>X</kbd> to start over. In `_update()`, find the `if won then` block you just added. Put the highlighted lines between `if won then` and `return`. Keep the `return` inside that same block.

```lua {2-7}
  if won then
    -- Use a fresh press of X to start over.
    if jump_pressed then
      won=false
      reset_player()
    end
    -- Finish this tick so the restart press can't also jump.
    return
  end
```

Run the cart and win. Let go of <kbd>X</kbd> if you’re holding it, then press it again. The square should pop back to the bottom ledge. `won=false` puts you back in the playing state, and `reset_player()` brings back the starting position and speed.

That same press ends at `return`, so the square waits for your next press before jumping.

#### C. Show the restart control

Tell the player how to restart. In `_draw()`, put this line just after `print("you made it!",4,4,7)`, before `else`.

```lua
    print("x to restart",4,12,7)
```

Run the cart and play one more round. You should see “x to restart” under “you made it!” Press <kbd>X</kbd> and check that the cart shows the title and controls again.

## Finished code

<a href="/play/pico-8/pixel-peak.p8" download>Download the finished Pixel Peak cartridge</a>. Drag the file into the desktop PICO-8 window, then type `run` at the prompt. You can also open the file in a text editor to compare its code with yours.

To save the cart you built, go back to the PICO-8 prompt and type `save pixel_peak.p8`. Next time, type `load pixel_peak.p8` from the same PICO-8 folder. [PICO-8 manual](https://www.lexaloffle.com/dl/docs/pico-8_manual.html)

## Try it yourself

1. **Draw a trail**

   In the finished cart’s `_draw()`, temporarily remove `cls(1)`. Run the cart, hold <kbd>Right</kbd>, and press <kbd>X</kbd> to jump. What stays behind as the square moves? You should see a yellow band along its path because the old positions stay on the screen. Restore `cls(1)` to clear the previous picture before each draw.

2. **Drop the player between two ledges**

   In `reset_player()`, change the starting position to `x=65,y=72`. Run the cart without pressing any keys. One pixel of the square is over the second ledge, so it should land there. Change `x=65` to `x=66` and try again. The square is still eight pixels wide. Does it land on either ledge? It falls through the gap and starts again at the same spot. Put back `x=8,y=104` when you’re done.

3. **Make the jump shorter**

   In `_update()`, change the jump line from `player.vy=-4` to `player.vy=-2.5`. Run the cart and try the first jump. Can the square still reach the next ledge, 16 pixels higher? Gravity adds 0.25 each tick, so this jump moves up 2.25 pixels on the first tick and less each time after that. It rises only 11.25 pixels before coming back down. Restore `player.vy=-4` so the original route works again.
