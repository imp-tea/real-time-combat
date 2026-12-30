-- Battle Views v1 returns colour only. The reviewed Papermon builds also
-- bind a readable depth24 canvas to the map before applying their lens.
-- Observe that one synchronous draw. Never bind, clear or own its depth.
local mod=...
local g=love.graphics
local Depth={}
Depth.__index=Depth

function Depth:view(api,...)
  if self.disabled then return (api.draw(...)) end
  -- Prefer the optional Battle Views accessor proposed in the guide.
  -- An unavailable depth texture still leaves a usable colour view.
  if type(api.depth)=="function" then
    local scene=api.draw(...)
    if scene then
      local ok,depth,scale=pcall(api.depth)
      if ok and type(scale)=="number" and scale>0 then return scene,depth,scale end
    end
    return scene
  end
  if not self.observe then return (api.draw(...)) end
  local bind=g.setCanvas
  local depth,ambiguous
  local function observe(...)
    local target=...
    if type(target)=="table" and target.depthstencil then
      if depth and depth~=target.depthstencil then ambiguous=true end
      depth=target.depthstencil
    end
    return bind(...)
  end
  g.setCanvas=observe
  local ok,scene=pcall(api.draw,...)
  if g.setCanvas==observe then g.setCanvas=bind end
  if not ok then error(scene,0) end
  if ambiguous then return scene end
  return scene,depth,.018
end

-- The projected size of one tile, multiplied by the view height in
-- tiles, is 1/(1-d*inverseDistance). Recover d at each pair of feet and
-- each terrain vertex, including height changes on the map. Compare in
-- the same perspective space as Papermon's light.glsl (clip scale .018).
local vertex=[[
varying highp float tile;
#ifdef VERTEX
vec4 position(mat4 transform, vec4 p) {
  tile=p.z;
  return transform*vec4(p.xy,0.,1.);
}
#endif
]]
local source=vertex..[[
#ifdef PIXEL
extern highp Image scenery;
extern highp float zoom;
extern highp vec4 lens; // height, inverse distance, tan(pitch), 2/clip scale
extern highp vec4 pose; // foot row, tile height (zero for terrain), reveal, ray end size
extern highp vec3 trail[17]; // transfer stroke in screen pixels and pixels per native pixel
extern highp vec4 axis; // ray start and direction divided by squared length, in pixels
vec4 effect(vec4 tint, Image image, vec2 uv, vec2 pixel) {
  vec4 ink=Texel(image,uv)*tint;
  // Additive glows can have nonzero colour with zero alpha.
  if (all(equal(ink,vec4(0.)))) return ink;
  highp vec2 screen=pixel/love_ScreenSize.xy;
  highp float surface=(.5-Texel(scenery,(screen-.5)/zoom+.5).r)*lens.w;
  highp float size=tile;
  highp float bias=pose.z;
  if (pose.w<0.) {
    // The core, additive glow and head all use the nearest point on
    // the visible part of the curve. Short throws can double back.
    highp float best=1.e12;
    for (int i=1;i<=16;i++) {
      highp vec3 a=trail[i-1], ab=trail[i]-a;
      highp float t=clamp(dot(pixel-a.xy,ab.xy)/max(.0001,dot(ab.xy,ab.xy)),0.,1.);
      highp vec2 delta=pixel-(a.xy+t*ab.xy);
      highp float d=dot(delta,delta);
      if (d<best) {
        best=d;
        size=(a.z+t*ab.z)*16./love_ScreenSize.y;
      }
    }
    bias=.08;
  } else if (pose.w>0.) {
    // Inverse distance is linear along a projected straight line.
    highp float t=clamp(dot(pixel-axis.xy,axis.zw),0.,1.);
    size=mix(pose.y,pose.w,t);
    bias=.12;
  } else if (pose.y>0.) {
    size=pose.y;
    highp float up=(pose.x-screen.y)/size;
    // Rise along an upright plane above the feet. Below them follow
    // the floor so contact shadows don't disappear into the ground.
    bias=max(up*lens.z,-up/lens.z)+.08;
  }
  highp float k=max(.25,1./(size*lens.x)-bias*lens.y);
  highp float gap=surface-(1./k-1.)/lens.y;
  if (gap<=0.) return ink;
  // Only show silhouettes for fighters behind deep cover. Keep the
  // contact shadow out of the outline and let grass hide the toes.
  if (pose.y<=0. || pose.z==0. || ink.a<.33) return vec4(0.);
  float hint=smoothstep(.62,1.3,gap*k*k);
  vec2 edge=vec2(max(1.,floor(size*love_ScreenSize.y/32.)),0.);
  vec2 dx=edge/love_ScreenSize.xy,dy=edge.yx/love_ScreenSize.xy;
  float sides=min(Texel(image,uv-dx).a,Texel(image,uv+dx).a);
  float ends=min(Texel(image,uv-dy).a,Texel(image,uv+dy).a);
  bool rim=min(sides,ends)<.33;
  vec3 shade=rim ? vec3(.86,.97,1.) : vec3(.07,.13,.23);
  return vec4(shade,1.)*(hint*ink.a*(rim ? .8 : pose.z));
}
#endif
]]

-- The mesh supplies native map coordinates for the ridge. Sample the
-- finished terrain in screen space. Reject foreground geometry at BOTH
-- ends of a displacement so a tree cannot smear onto the ground beside it.
local waveSource=[[
#ifdef PIXEL
extern highp Image scenery;
extern highp float zoom;
extern Image floorTex;
extern highp vec4 lens;
extern vec4 plane;
extern vec3 wave;
vec4 effect(vec4 tint, Image image, vec2 uv, vec2 pixel) {
  vec2 crest=ridge(uv*plane.xy-plane.zw,wave.x,wave.y,wave.z);
  if (crest.x==0. && abs(crest.y)<.001) discard;
  highp vec2 screen=pixel/love_ScreenSize.xy;
  highp float k=max(.25,1./(tile*lens.x)-.2*lens.y);
  highp float limit=(1./k-1.)/lens.y;
  if ((.5-Texel(scenery,(screen-.5)/zoom+.5).r)*lens.w>limit) discard;
  highp vec2 sampleUV=screen+vec2(0.,crest.x*tile/16.);
  // Moving down the screen also moves closer to the lens on level ground.
  highp float stepDepth=crest.x/(16.*lens.z);
  if ((.5-Texel(scenery,(sampleUV-.5)/zoom+.5).r)*lens.w>limit+stepDepth/(k*k)) sampleUV=screen;
  return shadeRidge(Texel(floorTex,sampleUV),crest.y);
}
#endif
]]

function Depth:wave(canvas,mesh,plane,a)
  if not self.active then return end
  local wave=a.wave
  if not self.warp then
    self.warp=g.newShader(vertex..wave.profile..waveSource)
    self.warp:send("floorTex",self.body)
  end
  local shader=self.warp
  shader:send("scenery",self.scenery)
  shader:send("lens",self.lens)
  shader:send("zoom",self.zoom)
  shader:send("plane",{plane.width,plane.height,a.x+8-plane.x,a.y+8-plane.y})
  shader:send("wave",{wave.front,wave.width,wave.height})
  g.push("all")
  g.setColor(1,1,1,1)
  g.setBlendMode("replace","premultiplied")
  g.setCanvas(self.body)
  g.draw(canvas)
  g.setCanvas(canvas)
  g.setShader(shader)
  g.draw(mesh)
  g.pop()
  shader:send("scenery",self.body)
end

local function prepare(self,depth,clip,w,h,tall,pitch,fov,zoom)
  if depth:getFormat()~="depth24" or not depth:isReadable()
      or depth:getWidth()~=w or depth:getHeight()~=h then return end
  if not self.shader then self.shader=g.newShader(source) end
  if not self.body then self.body=g.newCanvas(w,h,{dpiscale=1}) end
  self.shader:send("scenery",depth)
  self.scenery=depth
  self.lens={tall,2*math.tan(fov/2)/tall,math.tan(pitch),2/clip}
  self.zoom=zoom
  self.shader:send("zoom",zoom)
  self.shader:send("lens",self.lens)
  return true
end

function Depth:begin(depth,...)
  self.active=false
  if not depth then return end
  local ok,result=pcall(prepare,self,depth,...)
  if ok then self.active=result;return end
  self:close()
  self.disabled=true
  mod.log:warn("Papermon depth unavailable: "..tostring(result))
end

function Depth:paint(item,v,size,hint,axis,last,trail)
  local shader=self.shader
  shader:send("pose",{v,size,hint,trail and -1 or last or 0})
  if trail then shader:send("trail",unpack(trail)) end
  if axis then shader:send("axis",axis) end
  g.setShader(shader)
  g.draw(item)
  g.setShader()
end

function Depth:finish()
  self.scenery=nil
  -- Drop the borrowed texture before Papermon can resize its field.
  if self.active then self.shader:send("scenery",self.body) end
end

function Depth:close()
  self.scenery=nil
  if self.warp then self.warp:release();self.warp=nil end
  if self.shader then self.shader:release();self.shader=nil end
  if self.body then self.body:release();self.body=nil end
end

-- The clip multiplier is private to light.glsl. Keep the observer
-- limited to builds with a verified projection and depth attachment.
-- An exported depth() works independently of this list.
local observed={
  ["1.14.1"]=true,["1.14.2"]=true,
  ["1.15.0"]=true,["1.15.1"]=true,["1.15.2"]=true,
}
return function(version)
  return setmetatable({observe=observed[version]},Depth)
end
