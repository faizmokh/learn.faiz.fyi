pico-8 cartridge // http://www.pico-8.com
version 42
__lua__
function _init()
  angle=0
  inner_radius=24
  outer_radius=42
  radius=inner_radius
  -- Turn one hundredth of a revolution per update.
  turn_speed=1/100
  x_was_down=false
  score=0
  target=1
  beacons={{x=40,y=64},{x=64,y=22}}
  place_ship()
end

function place_ship()
  -- Scale the offsets by the radius, then add the center.
  ship_x=64+cos(angle)*radius
  ship_y=64+sin(angle)*radius
end

function _update()
  if btn(0) then
    angle=angle+turn_speed
  end
  if btn(1) then
    angle=angle-turn_speed
  end
  -- After a full turn, the angle wraps back around.
  angle=angle%1

  local x_down=btn(5) -- Button 5 is X.
  -- A fresh press starts with X up on the previous update.
  if x_down and not x_was_down then
    if radius==inner_radius then
      radius=outer_radius
    else
      radius=inner_radius
    end
  end
  x_was_down=x_down

  place_ship()
  check_beacon()
end

function check_beacon()
  local beacon=beacons[target]
  local dx=ship_x-beacon.x
  local dy=ship_y-beacon.y
  -- Compare squared distances. Six pixels squared is 36.
  if dx*dx+dy*dy<=36 then
    score=score+1
    target=3-target -- Switch between beacon 1 and beacon 2.
    sfx(0)
  end
end

function _draw()
  cls(1)
  circ(64,64,inner_radius,5)
  circ(64,64,outer_radius,5)
  print("+",63,62,13)
  local beacon=beacons[target]
  circ(beacon.x,beacon.y,5,10)
  circfill(beacon.x,beacon.y,1,7)
  -- Offset by half a tile to center the 8x8 sprite.
  spr(1,ship_x-4,ship_y-4)
  print("orbit patrol",4,5,12)
  print("score "..score,4,12,7)
  print("< > steer   x switch orbit",4,117,6)
end
__gfx__
00000000000c00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000000ccc0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000000c7c0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000000000cc7cc000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000000000c7c7c000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000ccccccc00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000000c9c0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000900000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
__sfx__
00080000180501c0501f0500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
