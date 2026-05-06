local physics = require("physics")
local anim8 = require("libraries.anim8")

local img = love.graphics.newImage("assets/images/characters/player.png")
local grid = anim8.newGrid(16, 16, img:getWidth(), img:getHeight(), 0, 0, 2)
local idle = anim8.newAnimation(grid(1, 1), 1)
local walk = anim8.newAnimation(grid("2-3", 1), 0.15)
local jump = anim8.newAnimation(grid(4, 1), 1)
local slide = anim8.newAnimation(grid(1, 2), 1)
local slideDown = anim8.newAnimation(grid(2, 2), 1)
local wallHang = anim8.newAnimation(grid(1, 3), 1)
local climb = anim8.newAnimation(grid(2, 3), 1)
local diveUp = anim8.newAnimation(grid(3, 2), 1)
local diveDown = anim8.newAnimation(grid(4, 2), 1)

local parImg = love.graphics.newImage("assets/images/particles/circle.png")
local starImg = love.graphics.newImage("assets/images/particles/star.png")

local player = {}

player.instances = {}

local baseWidth, baseHeight = 12, 12
local crouchHeight = 6

local offY = -2
local crouchOffY = -5

function player:init(world, map)
    self.isPlayer = true

    self.x = self.x + (16-baseWidth)/2
    self.width, self.height = baseWidth, baseHeight
    self.slideSpeed = 0
    self.crouching = false
    self.facing = 1
    self.animation = idle
    self.xInp = 0
    self.yInp = 0
    self.jump = false
    self.run = false
    self.state = "freeState"
    self.time = 0
    self.climbs = 0

    physics.init(self, world)

    self.onLandOnPlatform = function (platform, impact)
        if impact < 3 then return end

        table.insert(map.layers.Particles.objects, {
            maxLifeTime = 14, lifeTime = 14,
            x = self.x + self.width/2, y = self.y + self.height, rotation = 0,

            vx = 1, vy = -0.5, vr = 0,

            width = 16, height = 16,
            shape = "rectangle",
            visible = true,
            rectangle = {
                { x = self.x, y = self.y },
                { x = self.x + 16, y = self.y },
                { x = self.x + 16, y = self.y + 16 },
                { x = self.x, y = self.y + 16 }
            },

            image = parImg,
            ox = 4, oy = 4
        })
        table.insert(map.layers.Particles.objects, {
            maxLifeTime = 14, lifeTime = 14,
            x = self.x + self.width/2, y = self.y + self.height, rotation = 0,

            vx = -1, vy = -0.5, vr = 0,

            width = 16, height = 16,
            shape = "rectangle",
            visible = true,
            rectangle = {
                { x = self.x, y = self.y },
                { x = self.x + 16, y = self.y },
                { x = self.x + 16, y = self.y + 16 },
                { x = self.x, y = self.y + 16 }
            },

            image = parImg,
            ox = 4, oy = 4
        })
    end
    self.stickToFloor = 1

    table.insert(player.instances, self)
end

function player:crouch()
    local hDiff = crouchHeight - self.height
    self.height = self.height + hDiff
    self.y = self.y - hDiff
    self.crouching = true
end

function player:unCrouch(world)
    local hDiff = baseHeight - self.height

    local _, _, cols, len = world:check(self, self.x, self.y - hDiff, function (_, other) return other.physics and "cross" or nil end)
    for i = 1, len do
        local col = cols[i]

        local overlap = col.overlaps

        local touch = col.touch
        local current = col.itemRect
        local dy = touch.y-current.y
        if touch.x == current.x then
            local fix = math.abs(dy)
            if fix < 2 then overlap = false end
        end

        if overlap then goto continue end

        local other = col.other
        if other.solid.Bottom then return end

        ::continue::
    end

    self.height = self.height + hDiff
    self.y = self.y - hDiff
    self.crouching = false
end

local function approach(x, dir, target, up, down)
	if x * dir > target then
		x = x - down * dir
		if x * dir < target then
			x = target * dir
        end
	else
		x = x + up * dir
		if x * dir > target then
			x = target * dir
        end
    end

	return x
end

function player:isOnGround()
    return self.airTime <= 8
end

local bToInt = {[true]=1,[false]=0}
function player:freeState(world, map)
    if self.yInp == 1 then
        player.crouch(self)
        self.state = "slideState"
        self.slideSpeed = math.max(math.abs(self.vx), 3.5)
        if self.facing == -math.sign(self.vx) then
            self.vx = self.slideSpeed * self.facing
            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2, y = self.y + self.height, rotation = 0,

                vx = -self.facing, vy = -0.5, vr = 0.1,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = starImg,
                ox = 8, oy = 8
            })
        end
        return
    end

    local speed = self.run and 3 or 1.5
    if self.xInp ~= 0 then
        self.facing = self.xInp
        local accel = 0.1
        if not player.isOnGround(self) then accel = 0.12
        elseif self.xInp == -math.sign(self.vx) then accel = 0.4 end
        self.vx = approach(self.vx, self.xInp, speed, accel, player.isOnGround(self) and 0.2 or 0)
    end

    self.vy = self.vy + 0.2
    if player.isOnGround(self) then
        player.unCrouch(self, world)
        if self.xInp == 0 then
            self.vx = approach(self.vx, math.sign(self.vx), 0, 0, 0.3)
        end
        if self.jump then
            self.vy = -3
            self.airTime = math.huge
        end

        if self.vx == 0 then
            self.animation = idle
        else
            self.animation = walk
        end
    else
        self.animation = jump
        if self.onWall then
            self.state = "wallState"
            self.height = crouchHeight
            self.crouching = true
            self.vx = -self.wall
            self.climbs = 4

            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2 - self.wall * 8, y = self.y + self.height/2, rotation = 0,

                vx = -self.wall * 0.5, vy = -1, vr = 0,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = parImg,
                ox = 4, oy = 4
            })
            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2 - self.wall * 8, y = self.y + self.height/2, rotation = 0,

                vx = -self.wall * 0.5, vy = 1, vr = 0,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = parImg,
                ox = 4, oy = 4
            })
        end
    end
end

function player:slideState(world, map)
    if self.xInp ~= 0 then self.facing = self.xInp end

    self.vy = self.vy + 0.15

    self.vx = approach(self.vx, self.facing, self.slideSpeed, 0.15, 0.05)

    self.stickToFloor = 0
    self.slopeLaunching = true

    if player.isOnGround(self) then
        if self.jump then
            self.vy = -2.2
            self.airTime = math.huge
            self.state = "diveState"
            self.slopeLaunchFactor = 2
        end

        if self.facing == math.sign(self.groundSlope) then
            self.animation = slideDown
            self.slideSpeed = self.slideSpeed + math.abs(self.groundSlope) * 0.06
        else
            self.animation = slide
        end
    else
        self.animation = jump
    end

    if self.yInp ~= 1 then
        player.unCrouch(self, world)
        if not self.crouching then
            self.state = "freeState"
            self.stickToFloor = 1
            self.slopeLaunching = false
        end
    end
end

function player:diveState(world, map)
    self.vy = self.vy + 0.1

    if self.vy < 0 then
        self.animation = diveUp
    else
        self.animation = diveDown
    end

    self.vx = self.facing * (self.slideSpeed * ((1 + self.xInp * self.facing) * 0.5))

    self.stickToFloor = 0
    self.slopeLaunching = true

    if player.isOnGround(self) then
        self.state = "freeState"
        self.stickToFloor = 1
        self.slopeLaunching = false
        self.slopeLaunchFactor = 1
    end
end

function player:wallState(world, map)
    if self.vy < -1 then
        self.animation = climb
    else
        self.animation = wallHang
    end

    self.vy = approach(self.vy, -1, 0, 0.4, 0.3)
    if self.vy == 0 then
        if self.jump then
            self.vy = -4
            self.climbs = self.climbs - 1
            if self.xInp == self.wall then
                self.state = "freeState"
                self.vx = self.wall * 3
                self.facing = self.wall
                table.insert(map.layers.Particles.objects, {
                    maxLifeTime = 14, lifeTime = 14,
                    x = self.x + self.width/2 - self.facing * 4, y = self.y + self.height, rotation = 0,

                    vx = 0, vy = 0, vr = 0.1,

                    width = 16, height = 16,
                    shape = "rectangle",
                    visible = true,
                    rectangle = {
                        { x = self.x, y = self.y },
                        { x = self.x + 16, y = self.y },
                        { x = self.x + 16, y = self.y + 16 },
                        { x = self.x, y = self.y + 16 }
                    },

                    image = starImg,
                    ox = 8, oy = 8
                })
                return
            end
        end
        if self.climbs == 0 then
            self.state = "freeState"
            self.vx = self.wall * 3
            self.facing = self.wall
            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2 - self.facing * 4, y = self.y + self.height, rotation = 0,

                vx = 0, vy = 0, vr = 0.1,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = starImg,
                ox = 8, oy = 8
            })
            return
        end
    end
    if self.yInp == 1 then
        self.vy = self.vy + 0.5
        if self.xInp == -self.facing then
            self.state = "freeState"
            self.facing = self.xInp
            self.vx = self.xInp
            self.vy = 0
            return
        end
    end

    if not self.onWall then
        self.state = "freeState"
        if self.vy > 0 then
            self.vx = math.abs(self.vy) * self.facing
        end
        self.vy = 0
        return
    end

    self.vx = -self.wall
    self.facing = self.vx
end

function player:update(world, map, camera, dt)
    self.xInp = bToInt[love.keyboard.isDown("d")]-bToInt[love.keyboard.isDown("a")]
    self.yInp = bToInt[love.keyboard.isDown("s")]-bToInt[love.keyboard.isDown("w")]
    self.jump = love.keyboard.isDown("space")
    self.run = love.keyboard.isDown("lshift")

    self.time = self.time + 1

    player[self.state](self, world, map)

    physics.update(self, world)

    if self.y < 0 then self.y = 0 end

    if player.isOnGround(self) and (self.time % 4 == 1) then
        if math.abs(self.vx) > 2.5 then
            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2 - self.facing * 4, y = self.y + self.height, rotation = 0,

                vx = 0, vy = 0, vr = 0,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = parImg,
                ox = 4, oy = 4
            })
        end

        if self.facing == -math.sign(self.vx) then
            table.insert(map.layers.Particles.objects, {
                maxLifeTime = 14, lifeTime = 14,
                x = self.x + self.width/2 - self.facing * 2, y = self.y + self.height, rotation = 0,

                vx = -self.facing * 2, vy = -0.5, vr = 0,

                width = 16, height = 16,
                shape = "rectangle",
                visible = true,
                rectangle = {
                    { x = self.x, y = self.y },
                    { x = self.x + 16, y = self.y },
                    { x = self.x + 16, y = self.y + 16 },
                    { x = self.x, y = self.y + 16 }
                },

                image = parImg,
                ox = 4, oy = 4
            })
        end
    end

    camera.x, camera.y = camera.x + ((self.x + (MousePositionX - 455) * 0.4) - camera.x) * 0.1, camera.y + ((self.y + (MousePositionY - 256) * 0.4) - camera.y) * 0.1

    if self.animation == walk then
        self.animation:update(dt * math.abs(self.vx))
    else
        self.animation:update(dt)
    end
end

function player:draw()
    self.animation:draw(img, self.x + self.width/2, self.y + self.height / 2 + ((self.crouching and (self.state ~= "wallState")) and crouchOffY or offY), 0, self.facing, 1, 8, 8)
end

return player