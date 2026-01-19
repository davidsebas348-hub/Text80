--// AUTO TASKS + FLOTAR + EJECUTAR SCRIPT NOCOLLS EXTERNO
--// BOTON UNICO
--// RAW / LOCAL

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UIS = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

-- VARIABLES
local enabled = false
local tareasHechas = {}
local tareaActual
local bodyPos
local piso
local Character
local HRP

local DISTANCIA_ABAJO = 7
local TELEPORT_DIST = 50
local RANGO_SEGUIR = 20
local RANGO_ACTIVACION = 100

--====================--
-- ACTUALIZAR CHARACTER Y HRP
--====================--
local function actualizarCharacter()
	Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	HRP = Character:WaitForChild("HumanoidRootPart")
	
	-- Reaplicar BodyPosition si estaba activo
	if bodyPos then
		bodyPos.Parent = HRP
	end
end

LocalPlayer.CharacterAdded:Connect(actualizarCharacter)
if LocalPlayer.Character then actualizarCharacter() end

--====================--
-- FUNCIONES AUXILIARES
--====================--
local function estaEnTasks(obj)
	local current = obj.Parent
	while current do
		if current.Name == "Tasks" then
			return true
		end
		current = current.Parent
	end
	return false
end

local function promptValido(prompt)
	return prompt.Enabled and prompt:IsDescendantOf(Workspace)
end

local function promptTerminado(prompt)
	return not prompt or not prompt.Parent or not prompt:IsDescendantOf(Workspace)
end

local function presionarE()
	VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
end

local function soltarE()
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
end

local function obtenerPosicionTarea(parent)
	if parent:IsA("BasePart") then
		return parent.Position
	elseif parent:IsA("Model") and parent.PrimaryPart then
		return parent.PrimaryPart.Position
	end
	return nil
end

local function crearPiso(pos)
	if not piso then
		piso = Instance.new("Part")
		piso.Size = Vector3.new(6, 1, 6)
		piso.Anchored = true
		piso.CanCollide = true
		piso.Transparency = 1
		piso.Parent = Workspace
	end
	piso.Position = pos - Vector3.new(0, 0.5, 0)
end

local function crearBodyPosition(posY)
	if HRP then
		if not bodyPos then
			bodyPos = Instance.new("BodyPosition")
			bodyPos.MaxForce = Vector3.new(0, math.huge, 0)
			bodyPos.D = 50
			bodyPos.P = 1000
			bodyPos.Parent = HRP
		end
		bodyPos.Position = Vector3.new(HRP.Position.X, posY, HRP.Position.Z)
	end
end

--====================--
-- FUNCION PRINCIPAL PARA TAREAS
--====================--
local function seguirYFlotar(prompt)
	if tareasHechas[prompt] or not enabled then return end
	if not prompt:IsA("ProximityPrompt") then return end
	if not estaEnTasks(prompt) then return end
	if not promptValido(prompt) then return end

	tareasHechas[prompt] = true
	tareaActual = prompt

	local parent = prompt.Parent
	if not parent then return end

	local taskPos = obtenerPosicionTarea(parent)
	if not taskPos then return end
	local targetPos = taskPos - Vector3.new(0, DISTANCIA_ABAJO, 0)

	-- TELETRANSPORT inicial y piso
	if HRP then
		HRP.CFrame = CFrame.new(targetPos)
		crearPiso(targetPos)
		crearBodyPosition(targetPos.Y)
	end

	coroutine.wrap(function()
		while enabled and parent and promptValido(prompt) do
			if not Character or not HRP then
				actualizarCharacter()
			end

			-- MANTENER BodyPosition y piso
			crearBodyPosition(targetPos.Y)
			if piso then
				piso.Position = targetPos - Vector3.new(0,0.5,0)
			end

			local distanceTarea = (parent:IsA("BasePart") and (parent.Position - HRP.Position).Magnitude
				or (parent.PrimaryPart and (parent.PrimaryPart.Position - HRP.Position).Magnitude) or 0)

			-- TELETRANSPORT si estamos muy lejos
			local distanceJugador = HRP and (HRP.Position - targetPos).Magnitude or 0
			if HRP and distanceJugador > TELEPORT_DIST then
				HRP.CFrame = CFrame.new(targetPos)
			end

			-- MOVER la tarea hacia nosotros si estamos dentro del rango
			if distanceTarea <= RANGO_SEGUIR then
				if parent:IsA("BasePart") then
					parent.CFrame = CFrame.new(HRP.Position + HRP.CFrame.LookVector * 3)
				elseif parent:IsA("Model") and parent.PrimaryPart then
					parent:SetPrimaryPartCFrame(CFrame.new(HRP.Position + HRP.CFrame.LookVector * 3))
				end
			end

			-- PRESIONAR E si estamos dentro del rango
			if distanceTarea <= RANGO_ACTIVACION then
				presionarE()
			end

			RunService.RenderStepped:Wait()
		end

		-- SOLTAR E y mantener flotando en última posición
		soltarE()
		tareaActual = nil
		if HRP and bodyPos then
			bodyPos.Position = Vector3.new(HRP.Position.X, targetPos.Y, HRP.Position.Z)
		end
	end)()
end

--====================--
-- LOOP PRINCIPAL
--====================--
coroutine.wrap(function()
	while true do
		if enabled and HRP and not tareaActual then
			for _, obj in ipairs(Workspace:GetDescendants()) do
				if obj:IsA("ProximityPrompt") and estaEnTasks(obj) and obj.Enabled then
					seguirYFlotar(obj)
					break
				end
			end
		end
		RunService.RenderStepped:Wait()
	end
end)()

--====================--
-- BOTON UNICO ACTIVAR/DESACTIVAR
--====================--
local sg = Instance.new("ScreenGui", game.CoreGui)
sg.Name = "AutoTasksGUI"

local totalBtn = Instance.new("TextButton", sg)
totalBtn.Size = UDim2.new(0, 200, 0, 50)
totalBtn.Position = UDim2.new(0.5, -100, 0.9, 0)
totalBtn.BackgroundColor3 = Color3.fromRGB(200,40,40)
totalBtn.TextColor3 = Color3.new(1,1,1)
totalBtn.Text = "TP a Task"
totalBtn.Font = Enum.Font.SourceSansBold
totalBtn.TextSize = 20
totalBtn.Active = true
totalBtn.Draggable = true
Instance.new("UICorner", totalBtn).CornerRadius = UDim.new(0,12)

totalBtn.MouseButton1Click:Connect(function()
	enabled = not enabled

	-- EJECUTA SCRIPT NOCOLLISION EXTERNO
	loadstring(game:HttpGet("https://raw.githubusercontent.com/davidsebas348-hub/Text74/refs/heads/main/Text74.lua", true))()

	-- Si desactivamos, eliminamos BodyPosition y piso
	if not enabled then
		if bodyPos then bodyPos:Destroy(); bodyPos=nil end
		if piso then piso:Destroy(); piso=nil end
		tareaActual = nil
		soltarE()
	end
end)

UIS.InputBegan:Connect(function(input,gpe)
	if gpe then return end
	if input.KeyCode == Enum.KeyCode.M then
		totalBtn:Activate()
	end
end)
