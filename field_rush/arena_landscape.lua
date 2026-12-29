-- Native-pixel scenery for the arena canvas. Compile adjoining pixels into
-- horizontal runs once, so repeated trees and cliff faces share the art.
return function(box)
  local Landscape={}
  local function sprite(rows)
    local runs={}
    for j,row in ipairs(rows) do
      local start=1
      while start<=#row do
        local ink=row:sub(start,start)
        local stop=start+1
        while row:sub(stop,stop)==ink do stop=stop+1 end
        if ink~="." then runs[#runs+1]={start-1,j-1,stop-start,tonumber(ink)} end
        start=stop
      end
    end
    return function(palette,x,y,flip)
      for _,r in ipairs(runs) do
        box(palette[r[4]],x+(flip and 16-r[1]-r[3] or r[1]),y+r[2],r[3],1)
      end
    end
  end
  local leaves={0x153f3d,0x196148,0x23804c,0x40aa51,0x84ce5a,0xbce968,0x744432,0xba7541}
  local canopy=sprite({
    "......1111......","....11355311....","...1356565531...","..135655455531..",
    "..154545545441..",".13544344343431.",".14433433324541.","1342355433455431",
    "1433556544456541","1335454543345441","1234434332343431","1333223323322331",
    "1343354323433431","1243443334343421",".12333222333221.",".11222111222111.",
    "...1117877111...",".....178271.....","....17872771....","...1111111111...",
  })
  local wood={0x403035,0x754533,0x9c5c37,0xca8352,0xf3ba73,0xffdf95}
  local stump=sprite({
    ".....111111.....","...1145555411...","..146662266541..",".14652255226541.",
    ".15525444525541.",".14552255225531.",".12465522555431.",".13244555544321.",
    ".14332244223231.",".14342322313231.",".13341323142321.","1233213241423311",
    "1432113241322331","1121123411321131","....12231111.11.",".....111........",
  })
  -- Dark seams, angled strata and a broken light-catching lip. The same
  -- profile in colder colours forms the edges of the submerged shelves.
  local rock={0x483340,0x64424b,0x805758,0x9d7063,0xb98770,0xd6a482,0xefd1a3}
  local violet={0x272452,0x353069,0x473d8d,0x594bad,0x7460c3,0x9177df,0xb29af3}
  local face=sprite({
    "5555666665555445","6666777766655666","5666566654565556","4545455453434455",
    "3434443442333444","4234343333423334","3243333423323343","3234432322332333",
    "2233433423222323","2323344323232223","3322233322233222","2423223232233323",
    "3332222232223222","2322123212222212","2112122111211121","1111211111111211",
  })
  local outcrop=sprite({
    "4455556666644544","5555677776665555","6566765666666566","5456556655555455",
    "4545665555545544","3444554454445443","4344454443443434","3234434333434233",
    "3223433432334233","2233343433323322","2333232333232223","3322223232222322",
    "2223222222233222","2232223222222322","2122222122322212","2211211121121121",
  })
  local fan=sprite({
    ".....5.......5..","....44...5..46..",".5..34..44..34..","..4..34.34.34...",
    "..34..343..34.5.","...344.33..344..","..5..3443.34..5.","..34..334.3434..",
    "...344.43334....","..5..344333..45.","..34..33433443..","...343333333....",
    "....23323324....","..22232232222...",
  })
  local coral={0x382760,0x463382,0x60409a,0x9d62cc,0xffc6fc,0xe094f9}
  function Landscape.obstacle(t,i,x,y,rng)
    local kind=t.blocks[i]
    local flip=rng(1,2)==1
    if kind=="tree" or kind=="stump" then
      box(0x1f453b,x,y+11,16,5,.5)
      if kind=="tree" then canopy(leaves,x,math.max(0,y-4),flip)
      else stump(wood,x,y,flip) end
      return
    end
    local stone=kind=="cliff" and rock or violet
    local draw=rng(1,3)==1 and outcrop or face
    draw(stone,x,y,flip)
    if t.blocks[i-t.columns]==kind then
      box(stone[2],x,y,16,2,.82)
      box(stone[3],x,y+2,16,2,.7)
    else
      -- A chipped upper edge overhangs the face, catching the light.
      for u=0,12,4 do
        local h=rng(0,2)
        box(stone[5],x+u,y-h,4,h+2)
        box(stone[6],x+u,y-h,4,1)
      end
    end
    for _,d in ipairs({-1,1}) do
      if t.blocks[i+d]~=kind then
        local u=x+(d<0 and 0 or 14)
        box(stone[2],u,y+3,2,12,.68)
        box(stone[1],u,y+9,2,6,.6)
      end
    end
    if t.blocks[i+t.columns]~=kind then
      box(stone[1],x,y+16,16,3,.2)
      box(stone[1],x,y+16,16,1,.22)
    end
  end

  function Landscape.stairs(t,i,x,y)
    for k=0,15,4 do
      box(0x6d5660,x,y+k,16,4)
      box(0xf1dcca,x,y+k,16,1)
      box(0xc1acaa,x,y+k+1,16,2)
    end
    for _,d in ipairs({-1,1}) do
      if t.floor[i+d]~="stairs" then
        local u=x+(d<0 and 0 or 14)
        box(0x61444c,u,y,2,16)
        box(0xaa7d72,u,y,1,16)
      end
    end
  end

  -- Recessed, irregular banks along the trench. Bubbles and small sea
  -- fans sit on the shelf, away from the open channel.
  function Landscape.seabed(t,i,x,y,rng)
    if t.floor[i]=="deep" then
      for _,d in ipairs({-1,1}) do
        local function lip(u,v,horizontal)
          local function strip(c,p,width,alpha)
            local offset=d<0 and p or 16-p-width
            if horizontal then box(c,u,v+offset,4,width,alpha)
            else box(c,u+offset,v,width,4,alpha) end
          end
          local p=rng(0,2)
          strip(0x272057,3,4,.27)
          strip(0x5448a8,2,3,.76)
          strip(0x826ad0,0,p+2,1)
          strip(0xb196ed,p,1,.58)
        end
        for n=0,12,4 do
          if t.floor[i+d]~="deep" then lip(x,y+n,false) end
          if t.floor[i+d*t.columns]~="deep" then lip(x+n,y,true) end
        end
      end
      for k=1,3 do
        local u=x+rng(0,13)
        box(0x8f82df,u,y+rng(1,7),rng(1,3),rng(5,9),.07)
      end
    elseif not t.blocks[i] then
      if rng(1,14)==1 then fan(coral,x,y+1,rng(1,2)==1) end
      if rng(1,8)==1 then
        box(0xe1d4ff,x+5,y+7,2,1,.85);box(0xe1d4ff,x+4,y+8,1,2,.85)
        box(0xe1d4ff,x+7,y+8,1,2,.5);box(0xe1d4ff,x+5,y+10,2,1,.5)
        box(0xe1d4ff,x+9,y+3,2,2,.72)
      end
    end
  end
  return Landscape
end
