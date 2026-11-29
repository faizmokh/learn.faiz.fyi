pico-8 cartridge // http://www.pico-8.com
version 42
__lua__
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
