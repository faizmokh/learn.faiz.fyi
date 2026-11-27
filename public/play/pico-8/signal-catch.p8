pico-8 cartridge // http://www.pico-8.com
version 42
__lua__
function _init()
  -- At 30 updates per second, 600 ticks make a 20-second round.
  ticks_left=20*30
  spawn_in=1
  spawn_count=0
  drop_size=4
  drops={}
  -- A 20-pixel receiver starts centered at x=(128-20)/2.
  catcher={x=54,y=114,w=20,h=4}
  score=0
  goal=8
end

function _update()
  if ticks_left==0 then
    -- Button 5 is X. Only restart after the round is over.
    if btnp(5) then
      _init()
    end
    return
  end

  move_catcher()
  spawn_in=spawn_in-1
  if spawn_in==0 then
    spawn_drop()
    -- Wait one second before spawning the next drop.
    spawn_in=30
  end
  move_drops()
  ticks_left=ticks_left-1
end

function move_catcher()
  local dx=0
  -- Holding Left or Right moves the receiver 3 pixels each tick.
  if btn(0) then
    dx=dx-3
  end
  if btn(1) then
    dx=dx+3
  end
  -- Clamp the left edge to leave room for the receiver on screen.
  catcher.x=mid(0,catcher.x+dx,128-catcher.w)
end

function spawn_drop()
  spawn_count=spawn_count+1
  local points,color=1,11
  -- A remainder of 0 makes every fourth drop debris.
  if spawn_count%4==0 then
    points,color=-1,8
  end
  add(drops,{
    -- Round down to get a whole pixel from 0 to 128-drop_size.
    x=flr(rnd(129-drop_size)),
    y=16, -- Start below the status bar.
    points=points,
    color=color
  })
end

function move_drops()
  -- Walk backward so removing a drop cannot skip an unchecked one.
  for i=#drops,1,-1 do
    local drop=drops[i]
    drop.y=drop.y+2 -- Fall 2 pixels per tick.
    if hits_catcher(drop) then
      -- Debris can take a point away, down to a minimum of 0.
      score=max(0,score+drop.points)
      deli(drops,i)
    elseif drop.y>=128 then
      deli(drops,i)
    end
  end
end

function hits_catcher(drop)
  -- The ranges must share space both across and down.
  -- Next to each other with no shared pixel gives no catch.
  return drop.x<catcher.x+catcher.w
    and drop.x+drop_size>catcher.x
    and drop.y<catcher.y+catcher.h
    and drop.y+drop_size>catcher.y
end

function _draw()
  cls(1)
  for drop in all(drops) do
    rectfill(drop.x,drop.y,
      drop.x+drop_size-1,drop.y+drop_size-1,
      drop.color)
  end
  rectfill(catcher.x,catcher.y,
    catcher.x+catcher.w-1,catcher.y+catcher.h-1,10)

  rectfill(0,0,127,13,0)
  print("score "..score.."/"..goal,6,4,7)
  -- Round up so the display reaches 0 only when time runs out.
  print(ceil(ticks_left/30).."s",108,4,7)
  if ticks_left==0 then
    rectfill(22,47,105,74,0)
    if score>=goal then
      print("signal found!",38,53,11)
    else
      print("signal lost",42,53,8)
    end
    print("x to play again",34,64,6)
  end
end
