---
title: Build your first PICO-8 platformer
description: Make a tiny platformer and learn how game loops, jumping, collisions, and win states work.
tags: [Tutorial, Game development, PICO-8, Lua]
---

You’re going to make **Pixel Peak**, a tiny platformer where a yellow square jumps from ledge to ledge to reach a pink flag. You’ll start with the square and give it something new to do each time you run the cart. If you get stuck along the way, you can compare your cart with the [finished code](#finished-code).

![Pixel Peak in PICO-8. A yellow square starts on the bottom-left ledge, and a pink flag sits on the highest ledge.](/images/pico-8-platformer/pixel-peak.png)

## See the game loop

### 1. Draw a square

Open PICO-8 on your desktop, or grab a keyboard and use the [free PICO-8 Education Edition](https://www.pico-8-edu.com/) in your browser.

Start with an empty cart. From the command prompt, press <kbd>Esc</kbd> to open the code editor. Paste the code below, then press <span class="key-chord"><kbd>Ctrl</kbd><span class="key-chord-join">+</span><kbd>R</kbd></span> to run it. To get back to your code, press <kbd>Esc</kbd> once to stop the game and once more to open the editor.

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

Give the square somewhere to go. Put this inside the empty `_update()`.

```lua
  -- Move right by one pixel each tick.
  player.x=player.x+1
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

Let’s give you control of the square. In `_update()`, replace `player.x=player.x+1` with `move_horizontal()`. Then add this function at the end of the code.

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

Hold <kbd>Right</kbd>, let go, then try <kbd>Left</kbd>. The square moves while you hold a key and stops as soon as you release it.

Each tick starts with `dx=0`. That’s how far the square will move sideways this tick. `btn(0)` checks <kbd>Left</kbd> and subtracts `1.5` if it’s held. `btn(1)` does the same for <kbd>Right</kbd> and adds `1.5`. Hold <kbd>Right</kbd> from the start and the first update takes you from `8` to `9.5`.

Keep holding an arrow key at the edge of the screen. The square stays visible because `mid()` picks the middle of three numbers. If the next position would be `121`, the middle of `0`, `121`, and `120` is `120`. That leaves room for all eight pixels of the square.

## Make the player jump

### 4. Give the player a floor

The square has somewhere to stand once you draw a floor. In `_draw()`, add `rectfill(0,112,127,115,11)` just before `draw_player()`. The top of that green strip is at `y=112`.

In `_init()`, replace the line that sets up the player table with `reset_player()`. Add the function below at the end of the code so you can use the same starting values again later.

```lua {4}
function reset_player()
  -- vy is vertical velocity in pixels per tick.
  -- The feet start at y=112 (104+8), so the square starts grounded.
  player={x=8,y=104,w=8,h=8,vy=0,grounded=true}
end
```

Run the cart and the square should sit right on the green strip. Its top is at `104` and it’s eight pixels tall, so its feet meet the floor at `112`. That’s why `grounded` starts as `true`. The other new value, `vy`, is the square’s vertical speed in pixels per tick. It starts at zero.

### 5. Make the player fall and land

Now give the floor something to catch. Add `move_vertical()` just after `move_horizontal()` in `_update()`, then put this function at the end of the code.

```lua
function move_vertical()
  -- Gravity increases downward velocity by 0.25 each tick.
  player.vy=player.vy+0.25
  player.y=player.y+player.vy
  player.grounded=false

  -- Match the top of the green strip drawn in _draw().
  local floor_y=112
  if player.y+player.h>=floor_y then
    -- Set the square's top so its feet sit on the floor.
    player.y=floor_y-player.h
    player.vy=0
    player.grounded=true
  end
end
```

Starting from rest in the air, the square moves down 0.25 pixels on the first tick, 0.5 on the next, then 0.75. Its **velocity** is how far it moves each tick. The extra 0.25 that gravity adds to that velocity each tick is its **acceleration**.

Run the cart and hold an arrow. The square slides along the floor. Each update, gravity moves it down slightly, and the game checks where its feet ended up. If they reach or pass `112`, it puts the square’s top at `112-8`, zeroes `vy`, and marks it as grounded. The correction happens before the square is drawn, so it looks steady on the floor.

### 6. Jump when X is pressed

Start by adding `jump_held=false` just before `reset_player()` in `_init()`. Then put this code at the top of `_update()`, before `move_horizontal()`.

```lua {7-9}
  -- Button 5 is X.
  local x_down=btn(5)
  -- A fresh press means X was up last tick and is down now.
  local jump_pressed=x_down and not jump_held
  jump_held=x_down

  if jump_pressed and player.grounded then
    -- Start the jump upward. Smaller y values are higher on screen.
    player.vy=-4
  end
```

Run the cart and press <kbd>X</kbd>. Your square should hop off the floor. Try holding <kbd>X</kbd> through the landing. It’ll stay put until you let go and press again.

Try tapping <kbd>X</kbd> a second time in midair. The square keeps following the same arc because it has to be grounded to start a jump. When it does jump, `vy` goes to `-4` and gravity immediately brings it to `-3.75`. A negative `vy` moves the square up. Gravity keeps adding to `vy` until it turns positive and the square starts falling.

## Build the ledges

### 7. Draw the level

#### A. List the ledges

You’ve got a jump. Give it somewhere to take you by adding this list just before `reset_player()` in `_init()`. Each ledge has a left edge `x`, a top edge `y`, and a width `w`.

```lua
  -- Each ledge has a left edge (x), top (y), and width (w).
  ledges={
    {x=0,y=112,w=32},
    {x=38,y=96,w=28},
    {x=74,y=80,w=26},
    {x=105,y=64,w=23}
  }
```

#### B. Write the ledge drawing function

Put this function at the end of the code.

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

`all(ledges)` goes through the list one ledge at a time. For each one, `rectfill()` draws from the top-left corner to the last pixel across and down. The `+3` gives you four rows of pixels, and palette color `11` makes them green.

#### C. Draw the ledges each frame

In `_draw()`, replace the line that draws the floor with `draw_ledges()`. Keep it before `draw_player()` so the ledges are drawn first.

Run the cart and walk off the first ledge. The square floats right past the edge. You’ve changed what the level looks like, and `_update()` is still using the old floor rule.

### 8. Land on a ledge

Watch what happens to the square’s feet in the diagram. They move from just above the ledge to just below it in a single tick. That crossing is how you’ll spot a landing. You’ll build the check in pieces and hook it up in part E. Until then, the old floor still catches the square.

![During a fall, the square’s feet move from y=93 to y=97. That crosses the ledge top at y=96, where the game puts the feet.](/images/pico-8-platformer/ledge-landing.png)

#### A. Remember the feet before the move

In `move_vertical()`, insert this just before the gravity update, `player.vy=player.vy+0.25`.

```lua
  -- Save the feet before movement so we can check what they crossed.
  local old_feet=player.y+player.h
```

`player.y` gives you the top of the square. Add its height and you have the bottom edge, or its feet. Save that number before moving the square so you can compare it with where the feet end up. `local` keeps this copy inside the current call to `move_vertical()`.

#### B. Find ledges that share horizontal space

First, find out whether any ledge is under the square horizontally. Put this function at the end of the code. You’ll call it from `move_vertical()` once the landing check is ready.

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

For now, `return ledge` hands back the first ledge that passes those two comparisons. You’ll use `old_feet` in part D to narrow that down to a ledge you can land on.

#### C. Skip checks while rising

The square should be able to jump up through a ledge and land on top. To give it that first half, add this block inside `find_landing()`, just before `for ledge in all(ledges) do`.

```lua {2-3}
  -- Let the square pass through the underside of a one-way ledge.
  if player.vy<0 then
    return
  end
  local new_feet=player.y+player.h
```

When `vy` is negative, the square is moving up, so `return` exits without picking a ledge. That lets the square pass through the underside of a **one-way platform**. Once the square is falling, the function reads `new_feet` from its updated position. You now have two heights to compare, one from before the move and one from after it.

#### D. Check whether the feet crossed the ledge

In `find_landing()`, replace the line `if over_ledge then` with this block. Leave `return ledge` and its closing `end` in place.

```lua
    -- Land if the feet cross the top of a ledge we're over.
    -- Including equality keeps the square grounded when it's already there.
    if over_ledge and old_feet<=ledge.y
      and new_feet>=ledge.y then
```

Try the numbers from the diagram. The ledge is at `y=96`. Feet that move from `93` to `97` cross it. Now try `97` to `99`. Both heights are already below the ledge, so there’s nothing to land on.

Read the two height comparisons in order. `old_feet<=ledge.y` checks that the feet were at or above the ledge. `new_feet>=ledge.y` checks that they reached or passed it.

#### E. Use the new check in the game

Now let the ledges catch the square. In `move_vertical()`, replace the old floor check from `local floor_y=112` through the `end` that closes its `if`. Keep the final `end` that closes the function.

```lua
  local ledge=find_landing(old_feet)
  if ledge then
    -- Set the square's top so its feet sit right on the ledge.
    player.y=ledge.y-player.h
    player.vy=0
    player.grounded=true
  end
```

After moving the square, `find_landing(old_feet)` looks for a ledge it crossed. If it finds one, move the square up so its feet sit right on top, then set `vy` to zero. Setting `grounded` back to `true` means the next press of <kbd>X</kbd> can start another jump.

Try the first jump. Walk partway toward the right edge of the bottom ledge, then press <kbd>X</kbd> while holding <kbd>Right</kbd>. When you’re over the next ledge, let go of <kbd>Right</kbd> and watch the square land.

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

Missing a jump is part of playing a platformer. Give yourself another shot by adding this check at the end of `move_vertical()`, just before the function’s final `end`.

```lua
  -- Once the square's top is off screen, the whole square is gone.
  if player.y>=128 then
    reset_player()
  end
```

Walk off the first ledge without jumping. Once the square disappears, it should pop back to where it started. At `player.y=128`, even the top of the square is below the screen, so it’s time for `reset_player()` to put it back at the start with zero vertical speed.

## Give the game a goal

### 10. Draw the flag

#### A. Give the flag a position

Let’s put a flag at the top of the level. In `_init()`, add `flag={x=116,y=54,w=8,h=10}` just before `reset_player()`. The flag starts at `(116,54)` and its box is 8 pixels wide and 10 tall. Its bottom edge is at `54+10=64`, right where the top ledge begins.

#### B. Write the drawing function

Put this function at the end of the code.

```lua
function draw_flag()
  -- Draw the pole in white (7) and the cloth in pink (14).
  line(flag.x,flag.y,flag.x,flag.y+flag.h-1,7)
  rectfill(flag.x+1,flag.y,flag.x+flag.w-1,flag.y+3,14)
end
```

Draw the pole first with `line()` in palette color `7`, white. Then `rectfill()` starts one pixel to the right of the pole and fills in the flag with palette color `14`, pink.

#### C. Draw the flag each frame

In `_draw()`, put `draw_flag()` between `draw_ledges()` and `draw_player()` so the player is drawn in front of the flag. Run the cart and look for a small pink flag on the upper-right ledge.

### 11. Detect a win

Now give the flag a job. Its **hitbox** is the rectangle the game uses to decide whether you’ve reached it. The square has to overlap that box both sideways and vertically. Even the empty space under the pink cloth counts if it’s inside the box.

![A square directly below the flag shares its horizontal range but does not win. A square overlapping the flag’s hitbox horizontally and vertically wins.](/images/pico-8-platformer/flag-hitbox.png)

#### A. Check horizontal overlap

Start with the same sideways overlap you used for ledges. Put this function at the end of the code.

```lua
function touching_flag()
  -- Check for sideways overlap with the flag's hitbox.
  return player.x<flag.x+flag.w
    and player.x+player.w>flag.x
end
```

Look at the first panel. The square’s left edge is before the flag’s right edge, and the square’s right edge is past the flag’s left edge. This version of `touching_flag()` returns true for that square because it only checks the sideways overlap.

#### B. Add vertical overlap

Give `touching_flag()` two more comparisons. Add these lines after `and player.x+player.w>flag.x`, just before the function’s `end`.

```lua
    -- Also check vertical overlap. Touching edges give no overlap.
    and player.y<flag.y+flag.h
    and player.y+player.h>flag.y
```

Trace the first panel again. The square’s top is below the flag’s bottom, so the first new comparison fails. If the square jumped clear over the flag, the other comparison would fail because its bottom would be above the flag’s top.

All four comparisons have to pass, so only the second panel counts as a win. If the edges just touch, there’s no shared area.

#### C. Give the game a place to remember the win

The game needs to remember whether you’re still playing or have already won. Those are its two **states**. Add `won=false` just before `reset_player()` in `_init()` so each run starts in the playing state.

#### D. Show the current state

Give each state its own on-screen message. In `_draw()`, add this block just after `draw_player()`.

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

You’ve got a win message. Now give the game a reason to show it. Add this block at the end of `_update()`, just after `move_vertical()`.

```lua
  -- Check after movement and keep the win when the square moves away.
  if touching_flag() then
    won=true
  end
```

Climb up to the flag and watch for “you made it!” The game checks for contact after moving the square and settling any landing. Once `won` is true, it stays true even if you walk away. Try stepping away from the flag and watch the message stick around.

### 12. Freeze the win and let X restart

#### A. Freeze movement

Let the square stop when you win. In `_update()`, add this block after `jump_held=x_down`, before the jump and movement code.

```lua
  -- While won, skip the rest of the update so the square stays put.
  if won then
    return
  end
```

Touch the flag again and try moving. This time the square stays put. Once `won` is true, `return` ends each update before it gets to the movement code. PICO-8 still draws the square and the win message.

#### B. Let X start a new run

You’re already reading <kbd>X</kbd> before that early return, so you can use a fresh press to start over. Inside the new `if won then` block, add these lines before `return`.

```lua {3-4}
    -- Use a fresh press of X to start over.
    if jump_pressed then
      won=false
      reset_player()
    end
```

Win, let go of <kbd>X</kbd> if you’re holding it, then press it again. The square should pop back to the bottom ledge. `won=false` puts you back in the playing state, and `reset_player()` restores the starting position and speed.

That same press ends at `return`, so the square waits for your next press before jumping.

#### C. Show the restart control

Give anyone playing the cart a hint about the restart. In `_draw()`, add `print("x to restart",4,12,7)` just below the line that prints the win message. Play one more round to see the restart instruction under “you made it!”

## Finished code

Here’s the whole cart in one place. You can compare it with yours or paste it into the editor to play the finished game.

```lua
function _init()
  jump_held=false
  -- Each ledge has a left edge (x), top (y), and width (w).
  ledges={
    {x=0,y=112,w=32},
    {x=38,y=96,w=28},
    {x=74,y=80,w=26},
    {x=105,y=64,w=23}
  }
  -- The flag's base at 54+10 lines up with the top ledge at y=64.
  flag={x=116,y=54,w=8,h=10}
  won=false
  reset_player()
end

function _update()
  -- Button 5 is X.
  local x_down=btn(5)
  -- A fresh press means X was up last tick and is down now.
  local jump_pressed=x_down and not jump_held
  jump_held=x_down

  -- While won, skip the rest of the update so the square stays put.
  if won then
    -- Use a fresh press of X to start over.
    if jump_pressed then
      won=false
      reset_player()
    end
    -- Finish this tick so the restart press can't also jump.
    return
  end

  if jump_pressed and player.grounded then
    -- Start the jump upward. Smaller y values are higher on screen.
    player.vy=-4
  end

  move_horizontal()
  move_vertical()

  -- Check after movement and keep the win when the square moves away.
  if touching_flag() then
    won=true
  end
end

function _draw()
  -- Clear the last frame with palette color 1 (dark blue).
  cls(1)
  draw_ledges()
  draw_flag()
  draw_player()

  if won then
    -- print takes text, x, y, and color. Color 7 is white.
    print("you made it!",4,4,7)
    print("x to restart",4,12,7)
  else
    print("pixel peak",4,4,7)
    print("arrows move / x jumps",4,12,7)
  end
end

function draw_player()
  rectfill(
    player.x,player.y,
    -- rectfill includes the last pixel. Color 10 is yellow.
    player.x+player.w-1,player.y+player.h-1,10
  )
end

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

function reset_player()
  -- vy is vertical velocity in pixels per tick.
  -- The feet start at y=112 (104+8), so the square starts grounded.
  player={x=8,y=104,w=8,h=8,vy=0,grounded=true}
end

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

  -- Once the square's top is off screen, the whole square is gone.
  if player.y>=128 then
    reset_player()
  end
end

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

function draw_ledges()
  for ledge in all(ledges) do
    rectfill(
      -- y through y+3 gives four rows. Color 11 is green.
      ledge.x,ledge.y,ledge.x+ledge.w-1,ledge.y+3,11
    )
  end
end

function draw_flag()
  -- Draw the pole in white (7) and the cloth in pink (14).
  line(flag.x,flag.y,flag.x,flag.y+flag.h-1,7)
  rectfill(flag.x+1,flag.y,flag.x+flag.w-1,flag.y+3,14)
end

function touching_flag()
  -- Check for sideways overlap with the flag's hitbox.
  return player.x<flag.x+flag.w
    and player.x+player.w>flag.x
    -- Also check vertical overlap. Touching edges give no overlap.
    and player.y<flag.y+flag.h
    and player.y+player.h>flag.y
end
```

When you’re ready to save your cart, go back to the command prompt and enter `save pixel_peak.p8`. Next time, enter `load pixel_peak.p8` from the same PICO-8 folder to pick up where you left off. [PICO-8 manual](https://www.lexaloffle.com/dl/docs/pico-8_manual.html)

## Try it yourself

1. **Draw a trail**

   In the finished cart’s `_draw()`, temporarily remove `cls(1)`. Run the cart, hold <kbd>Right</kbd>, and press <kbd>X</kbd> to jump. What stays behind as the square moves? You should see a yellow band along its path because the old positions stay on the screen. Restore `cls(1)` to clear the previous picture before each draw.

2. **Drop the player from higher up**

   In `reset_player()`, change `y=104` to `y=72` and run the cart without touching the controls. Watch how the square starts slowly, speeds up, and settles on the first ledge. The x position is still 8, so the ledge catches it once its feet cross y=112. Restore `y=104` to start on the ledge again.

3. **Make the jump shorter**

   In `_update()`, change the jump line from `player.vy=-4` to `player.vy=-2.5`. Run the cart and try the first jump. Can the square still reach the next ledge, 16 pixels higher? Gravity adds 0.25 each tick, so this jump moves up 2.25 pixels on the first tick and less each time after that. It rises only 11.25 pixels before coming back down. Restore `player.vy=-4` so the original route works again.
