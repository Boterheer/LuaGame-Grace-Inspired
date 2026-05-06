math.randomseed(os.time())

love.graphics.setDefaultFilter("nearest", "nearest")

function math.sign(x)
    return x > 0 and 1 or x < 0 and -1 or 0
end

local noise = require("libraries.noise.noise")
local bradr = require("libraries.badr")
local tick = require("libraries.tick")
local sti = require("libraries.sti")
local push = require("libraries.push")
local bump = require("libraries.bump")
local physics = require("physics")
local player = require("player")
local xp = require("xp")
local platform = require("platform")
local sunny = require("sunny")

local gameWidth, gameHeight = 910, 512
local windowWidth, windowHeight = love.window.getDesktopDimensions()
windowWidth, windowHeight = windowWidth / 2, windowHeight / 2

push:setupScreen(gameWidth, gameHeight, windowWidth, windowHeight, {
    fullscreen = false,
    resizable = true
})
push:setBorderColor(0, 0, 0)

local mainComponent = bradr {  }

local camera = {
    x = 0,
    y = 0,
}
local map
local world

local objTypes = {
    Xp = xp,
    Player = player,
    Platform = platform,
    Sunny = sunny
}

local objOrder = {
    Player = 2,
    Platform = 3,
    Sunny = 1,
    Xp = 0
}

local playlist = {
    love.audio.newSource("assets/music/Relaxed Scene.mp3", "stream"),
    love.audio.newSource("assets/music/Diamonds.mp3", "stream"),
    love.audio.newSource("assets/music/No More.mp3", "stream"),
    love.audio.newSource("assets/music/Solitaire.mp3", "stream"),
    love.audio.newSource("assets/music/Convenience Store.mp3", "stream"),
    love.audio.newSource("assets/music/Waltzing Flutes.mp3", "stream"),
    love.audio.newSource("assets/music/Clair de Lune.mp3", "stream"),
}

local function randomInts(min, max, amt)
    local numbers = {}
    for i = min, max, 1 do
        numbers[#numbers + 1] = i
    end

    for i = #numbers, 2, -1 do
        local j = math.random(i)
        numbers[i], numbers[j] = numbers[j], numbers[i]
    end

    local result = {}
    for i = 1, amt do
        result[i] = numbers[i]
    end

    return result
end

local function spawnXp(tObjects)
    if Level == 1 then
        for i = #tObjects, 1, -1 do
            local obj = tObjects[i]
            if obj.name ~= "Xp" then goto continue end
            if obj.properties.tutorial then
                objTypes[obj.name].init(obj, world, map)
            else
                table.remove(tObjects, i)
            end
            ::continue::
        end
        return
    end

    local xps = {}
    for i = #tObjects, 1, -1 do
        local obj = tObjects[i]
        if obj.name ~= "Xp" then goto continue end
        if obj.properties.tutorial then
            table.remove(tObjects, i)
        else
            table.insert(xps, obj)
        end
        ::continue::
    end

    local ints = randomInts(1, #xps, (MaxXp/20)+2)
    local spawned = {}
    for _, i in ipairs(ints) do
        local obj = xps[i]
        objTypes[obj.name].init(obj, world, map)
        spawned[obj] = true
    end

    for i = #tObjects, 1, -1 do
        local obj = tObjects[i]
        if (obj.name == "Xp") and (not spawned[obj]) then table.remove(tObjects, i) end
    end
end

local musicId = 1
local music = playlist[musicId]
function LoadMap(path)
    love.audio.stop()

    Dead = nil

    player.instances = {}
    xp.instances = {}
    xp.destroyed = {}

    local items, len = world:getItems()
    for i = 1, len do
        world:remove(items[i])
    end

    camera = {
        x = 0,
        y = 0,
    }

    map = sti(path, { "bump" })

    map:bump_init(world)

    local solids = map.layers.Solids
    solids.visible = false
    for _, obj in ipairs(solids.objects) do
        physics.init(obj, world)
    end

    if Level > 1 then
        map.layers.Tutorial.visible = false
    end

    local objects = map.layers.Objects
    table.sort(objects.objects, function (a, b) return objOrder[a.name] < objOrder[b.name] end)

    for _, obj in ipairs(objects.objects) do
        if obj.name == "Xp" then goto continue end
        objTypes[obj.name].init(obj, world, map)
        ::continue::
    end
    spawnXp(objects.objects)

    function objects:update(dt)
        for _, obj in ipairs(self.objects) do
            objTypes[obj.name].update(obj, world, map, camera, dt)
        end
    end

    function objects:draw()
        for i = #self.objects, 1, -1 do
            local obj = self.objects[i]
            objTypes[obj.name].draw(obj)
        end
    end

    local particles = map.layers.Particles
    function particles:update(dt)
        for i = #self.objects, 1, -1 do
            local obj = self.objects[i]

            obj.x, obj.y = obj.x + obj.vx, obj.y + obj.vy
            obj.rotation = obj.rotation + obj.vr

            obj.lifeTime = obj.lifeTime - 1
            if obj.lifeTime < 0 then
                table.remove(self.objects, i)
            end
        end
    end

    function particles:draw()
        for i = #self.objects, 1, -1 do
            local obj = self.objects[i]
            love.graphics.draw(obj.image, obj.x, obj.y, obj.rotation, obj.lifeTime/obj.maxLifeTime, obj.lifeTime/obj.maxLifeTime, obj.ox, obj.oy)
        end
    end
end

function love.load()
    Xp = 0
    MaxXp = 20
    Level = 1

    MousePositionX = 0
    MousePositionY = 0

    tick.rate = 1/60

    Dead = nil

    noise.init()
    world = bump.newWorld(64)

    LoadMap("assets/maps/testWorld/lua/testLevel.lua")
end

local deathTime = 120
local deathSound = love.audio.newSource("assets/sounds/death.wav", "stream")
function love.update(dt)
    local mx, my = push:toGame(love.mouse.getPosition())
    if mx then MousePositionX = mx end
    if my then MousePositionY = my end

    mainComponent:update()

    if Dead then
        deathTime = deathTime - 1
        if deathTime == 119 then
            love.audio.stop()
            deathSound:play()
        end
        if deathTime < 0 then
            deathTime = 120
            LoadMap("assets/maps/testWorld/lua/testLevel.lua")
        end
    else
        if not music:isPlaying() then
            musicId = (musicId % #playlist) + 1
            music = playlist[musicId]
            music:play()
        end
        local levelBef = Level
        map:update(dt)
        if Level > levelBef then
            LoadMap("assets/maps/testWorld/lua/testLevel.lua")
        end
    end

    if camera.x < gameWidth/2 then camera.x = gameWidth/2 end
    if camera.y < gameHeight/2 then camera.y = gameHeight/2 end
    if camera.x > map.width*16 - gameWidth/2 then camera.x = map.width*16 - gameWidth/2 end
    if camera.y > map.height*16 - gameHeight/2 then camera.y = map.height*16 - gameHeight/2 end
end

local noiseShader = noise.build_shader("libraries/noise/noise.frag")

local bg = love.graphics.newImage("assets/images/background.png")
local backgroundShader = love.graphics.newShader([[
    extern float time;
    extern Image noise;
    extern Image secondNoise;

    vec3 hsv2rgb(vec3 c)
    {
        vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
        vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
        return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
    }

    vec4 effect(vec4 color, Image image, vec2 uvs, vec2 screen_coords)
    {
        return clamp(Texel(noise, uvs) * Texel(secondNoise, uvs), 0.2, 1) * vec4(hsv2rgb(vec3((300 + sin(time * 0.6) * 20 + uvs.y * 40) / 360, 1, 1)), 1);
    }
]])

local xpGlowShader = love.graphics.newShader([[
    extern float time;
    extern vec2 camPos;
    extern int xpAmt;
    extern vec2 xpPos[64];
    extern bool xpDestroyed[64];
    extern float xpDestroyedTime[64];

    vec4 effect(vec4 color, Image image, vec2 uvs, vec2 screen_coords)
    {
        vec4 outCol = Texel(image, uvs) * color;
        vec2 worldPos = screen_coords + camPos;

        float glow = 0.0;

        for (int i = 0; i < xpAmt; i++)
        {
            vec2 d = worldPos - xpPos[i];
            float dist = dot(d, d);

            float radius = 80.0 + abs(sin(time)) * 20;
            if (xpDestroyed[i])
            {
                float diff = time - xpDestroyedTime[i];
                radius -= ((-3*diff*diff) + (5*diff*diff) - diff) * 256;
            }
            if ((radius > 0) && (dist < radius*radius))
            {
                glow += 1 - (dist / (radius*radius));
            }
        }

        glow *= 0.5;
        outCol += vec4(glow * (244/255.0), glow * (218/255.0), glow * (35/255.0), 0);
        return outCol;
    }
]])

local noiseCanvas = love.graphics.newCanvas(910, 512)
local secondNoiseCanvas = love.graphics.newCanvas(910, 512)

local drawHitboxes = false
function love.draw()
    local time = love.timer.getTime()

    love.graphics.setCanvas(noiseCanvas)
    noise.sample(noiseShader, noise.types.perlin2d, 910, 512, math.sin(time) - time * 0.2, math.sin(time + 0.5) + time * 0.5, 4, 2 + (math.cos(time * 0.5) + 1) * 4)
    love.graphics.setCanvas()

    love.graphics.setCanvas(secondNoiseCanvas)
    noise.sample(noiseShader, noise.types.perlin2d, 910, 512, math.sin(time) + 500 + time * 0.4, math.sin(time + 2) + 500 + time * 0.1, 3, 3)
    love.graphics.setCanvas()

    push:start()

    if not Dead then
        backgroundShader:send("time", time)
        backgroundShader:send("noise", noiseCanvas)
        backgroundShader:send("secondNoise", secondNoiseCanvas)
        love.graphics.setShader(backgroundShader)
        love.graphics.draw(bg)
        love.graphics.setShader()
    end

    if Dead then
        love.graphics.push()
        love.graphics.translate(-camera.x + gameWidth/2, -camera.y + gameHeight/2)
        Dead[2].draw(Dead[1])
        love.graphics.pop()
    else
        if #xp.instances > 0 then
            local positions = {}
            local destroyed = {}
            local destroyedTime = {}
            for _, value in ipairs(xp.instances) do
                table.insert(positions, { value.x + value.width/2, value.y + value.height/2 })
                table.insert(destroyed, value.destroyed and true or false)
                table.insert(destroyedTime, value.destroyed or 0)
            end

            xpGlowShader:send("time", time)
            xpGlowShader:send("camPos", { camera.x - gameWidth/2, camera.y - gameHeight/2 })
            xpGlowShader:send("xpAmt", #xp.instances)
            xpGlowShader:send("xpPos", unpack(positions))
            xpGlowShader:send("xpDestroyed", unpack(destroyed))
            xpGlowShader:send("xpDestroyedTime", unpack(destroyedTime))
            love.graphics.setShader(xpGlowShader)
        end
        map:draw(-camera.x + gameWidth/2, -camera.y + gameHeight/2)
        love.graphics.setShader()

        if drawHitboxes then map:bump_draw(-camera.x + gameWidth/2, -camera.y + gameHeight/2) end
    end

    mainComponent:draw()
    love.graphics.print(love.timer.getFPS(), 4, 4)

    push:finish()
end

function love.resize(w, h)
    push:resize(w, h)
end

function love.keypressed(key, _, isRepeat)
    if isRepeat then return end

    if key == "up" then tick.rate = 1/5 end
    if key == "down" then tick.rate = 1/60 end

    if key == "h" then drawHitboxes = not drawHitboxes end

    if key == "f11" then love.window.setFullscreen(not love.window.getFullscreen()) end

    if key == "r" then LoadMap("assets/maps/testWorld/lua/testLevel.lua") end
end