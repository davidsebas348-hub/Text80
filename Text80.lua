--// AUTO TASKS + FLOTAR + NOCOLLISION + INTERACCIÓN
--// TOGGLE GLOBAL

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

--====================--
-- ESTADO GLOBAL
--====================--
getgenv().AutoTasks = getgenv().AutoTasks or false
getgenv().AutoTasks = not getgenv().AutoTasks

local tareasHechas = {}
local tareaActual = nil

local bodyPos = nil
local piso = nil
local Character = nil
local HRP = nil
local NoclipConn = nil
local function limpiarBody()
	if bodyPos then
		bodyPos:Destroy()
		bodyPos = nil
	end

	if HRP then
		HRP.AssemblyLinearVelocity = Vector3.zero
		HRP.AssemblyAngularVelocity = Vector3.zero
	end
end

-- CONFIG
local DISTANCIA_ABAJO = 7
local TELEPORT_DIST = 50
local RANGO_SEGUIR = 20
local RANGO_ACTIVACION = 100
local ultimoTiempoTarea = 0

--====================--
-- N O C L I P
--====================--
local function activarNoclip()
	if NoclipConn then return end

	NoclipConn = RunService.Stepped:Connect(function()
		if not getgenv().AutoTasks or not tareaActual then
			if NoclipConn then
				NoclipConn:Disconnect()
				NoclipConn = nil
			end
			return
		end

		if Character then
			for _, part in ipairs(Character:GetDescendants()) do
				if part:IsA("BasePart") then
					part.CanCollide = false
				end
			end
		end
	end)
end

local function desactivarNoclip()
	if NoclipConn then
		NoclipConn:Disconnect()
		NoclipConn = nil
	end
end

--====================--
-- CHARACTER UPDATE
--====================--
local function actualizarCharacter()
	Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	HRP = Character:WaitForChild("HumanoidRootPart")

end

LocalPlayer.CharacterAdded:Connect(actualizarCharacter)
if LocalPlayer.Character then actualizarCharacter() end

--====================--
-- HELPERS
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

local function presionarE()
	VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
end

local function soltarE()
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
end

local function obtenerPos(obj)
	if obj:IsA("BasePart") then
		return obj.Position
	elseif obj:IsA("Model") and obj.PrimaryPart then
		return obj.PrimaryPart.Position
	end
	return nil
end

--====================--
-- PISO + BODY POSITION
--====================--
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

local function crearBody(posY)
	if not HRP then return end

	if not bodyPos then
		bodyPos = Instance.new("BodyPosition")
		bodyPos.MaxForce = Vector3.new(1e5, 1e6, 1e5)
		bodyPos.D = 120
		bodyPos.P = 5000
		bodyPos.Parent = HRP
	end

	bodyPos.Position = Vector3.new(HRP.Position.X, posY, HRP.Position.Z)
end

--====================--
-- EJECUTAR TAREA
--====================--
local function ejecutarTarea(prompt)
	if tareasHechas[prompt] or not getgenv().AutoTasks then return end
	if not prompt:IsA("ProximityPrompt") then return end
	if not estaEnTasks(prompt) then return end
	if not promptValido(prompt) then return end

	tareasHechas[prompt] = true
	tareaActual = prompt

	activarNoclip()

	local parent = prompt.Parent
	if not parent then return end

	local pos = obtenerPos(parent)
	if not pos then return end

	local target = pos - Vector3.new(0, DISTANCIA_ABAJO, 0)

	if HRP then
		HRP.CFrame = CFrame.new(target)
		crearPiso(target)
	end

	coroutine.wrap(function()
		while getgenv().AutoTasks and parent and promptValido(prompt) do
			if not Character or not HRP then
				actualizarCharacter()
			end

			crearBody(target.Y)

			if piso then
				piso.Position = target - Vector3.new(0, 0.5, 0)
			end

			local distObj = (parent:IsA("BasePart") and (parent.Position - HRP.Position).Magnitude)
				or (parent.PrimaryPart and (parent.PrimaryPart.Position - HRP.Position).Magnitude)
				or 0

			local distPlayer = (HRP.Position - target).Magnitude

			if distPlayer > TELEPORT_DIST then
				HRP.CFrame = CFrame.new(target)
			end

			if distObj <= RANGO_SEGUIR then
				local newPos = HRP.Position + HRP.CFrame.LookVector * 3

				if parent:IsA("BasePart") then
					parent.CFrame = CFrame.new(newPos)
				elseif parent:IsA("Model") then
					parent:SetPrimaryPartCFrame(CFrame.new(newPos))
				end
			end

			if distObj <= RANGO_ACTIVACION then
				presionarE()
			end

			RunService.RenderStepped:Wait()
		end

		soltarE()
tareaActual = nil
ultimoTiempoTarea = tick()
desactivarNoclip()
limpiarBody()
	end)()
end

--====================--
-- LOOP PRINCIPAL
--====================--
coroutine.wrap(function()
	while true do
		if getgenv().AutoTasks and HRP and not tareaActual then
			for _, obj in ipairs(Workspace:GetDescendants()) do
				if obj:IsA("ProximityPrompt") and estaEnTasks(obj) and obj.Enabled then
					ejecutarTarea(obj)
					ultimoTiempoTarea = tick()
					break
				end
			end
		end

		-- ⬇️ NUEVO: chequeo de inactividad
		if getgenv().AutoTasks and not tareaActual then
			if tick() - ultimoTiempoTarea > 8 then
				limpiarBody()
			end
		end

		task.wait(0.55)
	end
end)()
