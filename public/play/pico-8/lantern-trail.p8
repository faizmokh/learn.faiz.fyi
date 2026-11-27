pico-8 cartridge // http://www.pico-8.com
version 42
__lua__
function _init()
  board={
    "s..##",
    ".....",
    ".....",
    "####e"
  }
  -- Each tile gets a 16-pixel cell. The grid starts at pixel (24,25).
  cell=16
  origin_x,origin_y=24,25
  col,row=1,1
  arrow_held=false
  lit={}
  lamps,lit_count=0,0
  won=false

  -- Give each row a table for the lamps that light up.
  for y=1,#board do
    lit[y]={}
    for x=1,#board[y] do
      if tile_at(x,y)=="." then
        lamps=lamps+1
      end
    end
  end
end

function _update()
  -- Button 5 is X. Reset the board before handling any arrows.
  if btnp(5) then
    _init()
    return
  end
  if won then
    return
  end

  -- Buttons 0 to 3 are Left, Right, Up, and Down.
  local dx,dy=0,0
  if btn(0) then
    dx=-1
  elseif btn(1) then
    dx=1
  elseif btn(2) then
    dy=-1
  elseif btn(3) then
    dy=1
  end

  local arrow_down=dx~=0 or dy~=0
  -- Try one move when an arrow goes down after all arrows were up.
  if arrow_down and not arrow_held then
    try_step(col+dx,row+dy)
  end
  arrow_held=arrow_down
end

function try_step(x,y)
  -- Check the row first so board[y] exists before reading its length.
  if y<1 or y>#board then
    return
  end
  if x<1 or x>#board[y] then
    return
  end
  local tile=tile_at(x,y)
  -- Treat the start and every lit lamp as already visited.
  if tile=="#" or tile=="s" or lit[y][x] then
    return
  end
  if tile=="e" and lit_count<lamps then
    return
  end

  col,row=x,y
  if tile=="." then
    lit[y][x]=true
    lit_count=lit_count+1
  elseif tile=="e" then
    won=true
  end
end

function tile_at(x,y)
  -- Read just the character at column x of row y.
  return sub(board[y],x,x)
end

function _draw()
  cls(1)
  print("lantern trail",38,9,7)
  for y=1,#board do
    for x=1,#board[y] do
      local tile=tile_at(x,y)
      -- Column 1 and row 1 sit at the origin, so subtract 1.
      local px=origin_x+(x-1)*cell
      local py=origin_y+(y-1)*cell
      if tile~="#" then
        -- rectfill includes both ends. Leave a 1-pixel gap between tiles.
        rectfill(px,py,px+cell-2,py+cell-2,13)
      end
      if tile=="." then
        local color=5
        if lit[y][x] then
          color=10
        end
        -- Center a lamp with radius 3 in the 15-pixel tile.
        circfill(px+7,py+7,3,color)
      elseif tile=="e" then
        rect(px+4,py+4,px+10,py+10,11)
      end
    end
  end

  local px=origin_x+(col-1)*cell
  local py=origin_y+(row-1)*cell
  -- Inset the outline 2 pixels from each edge of the tile.
  rect(px+2,py+2,px+12,py+12,7)
  print("lamps "..lit_count.."/"..lamps,24,97,7)
  if won then
    print("trail lit!",70,97,11)
  end
  print("arrows move  x resets",24,110,6)
end
