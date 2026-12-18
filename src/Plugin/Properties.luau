local CoreGui = game:GetService("CoreGui")
local Selection = game:GetService("Selection")
local UserInputService = game:GetService("UserInputService")
local MiscData = require(script.Parent.MiscData)
local ViewportMessages = require(script.Parent.ViewportMessages)

local Properties = {}

local plugin: Plugin
local mouse: PluginMouse

local gui: typeof(script.Parent.Parent.Gui.Properties)
local propertyChangedConnections: { RBXScriptConnection } = {}

local propertyTemplates: { [string]: string }
local propertyFunctions: { [string]: (propertyObject: Instance, indexWith: string, propertyUI: Frame) -> () } = {}

local isObjectSelectionMode = false
local selectionModeType = ""
local selectingPropertyObject: Instance
local selectingPropertyIndexWith: string

local selectionOutline: SelectionBox = CoreGui:FindFirstChild("TBISLE_SelectionOutline") or Instance.new("SelectionBox")
selectionOutline.Name = "TBISLE_SelectionOutline"
selectionOutline.Parent = CoreGui
selectionOutline.Adornee = nil

function Properties.Init(p, ui)
	plugin = p
	mouse = p:GetMouse()
	gui = ui

	gui.Message.Visible = true
	gui.Message.Text = "nothing selected"

	Selection.SelectionChanged:Connect(updatePropertiesList)
	propertyTemplates = {
		Activator = "ActivatorElementReference",
		Deactivator = "ActivatorElementReference",

		BoolValue = "Bool",
		IntValue = "Int",
		NumberValue = "Number",
		ObjectValue = "PartReference",
		StringValue = "Text",
	}

	mouse.Button1Down:Connect(onClick)
	mouse.Move:Connect(onMouseMove)
	plugin.Deactivation:Connect(quitSelectionMode)
end

function updatePropertiesList()
	if isObjectSelectionMode then return end

	-- Clear old properties
	for _, connection in propertyChangedConnections do
		connection:Disconnect()
	end
	table.clear(propertyChangedConnections)

	for _, property in gui.List:GetChildren() do
		if not property:IsA("Frame") then continue end
		property:Destroy()
	end

	gui.Message.Visible = false

	-- check if selecting anything
	local selection = Selection:Get()
	if #selection == 0 then
		gui.Message.Visible = true
		gui.Message.Text = "nothing selected"
		return
	end

	-- create new property options
	for _, selected in selection do
		if not (
			selected:GetAttribute("ElementType")
			or selected:FindFirstChild("Configuration")
		) then continue end

		local newCatagory = gui.Templates.Category:Clone()
		newCatagory.Parent = gui.List
		newCatagory.Title.Text = selected.Name
		newCatagory.Visible = true

		local elementType = selected:GetAttribute("ElementType")
		if elementType and elementType ~= selected.Name then
			newCatagory.Title.Text ..= ` ({elementType})`
		end
		createProperty("Name", "Text", selected, "Name")

		if not selected:FindFirstChild("Configuration") then continue end
		for _, property in selected.Configuration:GetChildren() do
			if not property:IsA("ValueBase") then continue end

			local propertyType = propertyTemplates[property.Name]
			if not propertyType then
				propertyType = propertyTemplates[property.ClassName]
			end
			if not propertyType then continue end

			createProperty(property.Name, propertyType, property, "Value")
		end
	end

	if #gui.List:GetChildren() < 2 then
		gui.Message.Text = "Selected object(s) have no properties"
		gui.Message.Visible = true
	end
end

function createProperty(name: string, propertyType: string, propertyObject: Instance, indexWith: string)
	local propertyUI = gui.Templates:FindFirstChild(propertyType.."Property"):Clone()
	propertyUI.Parent = gui.List
	propertyUI.PropertyName.Text = name
	propertyUI.PropertyValue.Text = tostring(propertyObject[indexWith])
	propertyUI.Visible = true

	propertyFunctions[propertyType](propertyObject, indexWith, propertyUI)
end

-- FUNCTIONS FOR CHANGING PROPERTIES

function propertyFunctions.Bool(propertyObject: Instance, indexWith: string, propertyUI: typeof(gui.Templates.BoolProperty))
	table.insert(propertyChangedConnections, propertyUI.PropertyValue.MouseButton1Down:Connect(function()
		propertyObject[indexWith] = not propertyObject[indexWith]
		propertyUI.PropertyValue.Text = propertyObject[indexWith] and "true" or "false"
	end))
end

function propertyFunctions.Int(propertyObject: Instance, indexWith: string, propertyUI: typeof(gui.Templates.IntProperty))
	local prevNum

	table.insert(propertyChangedConnections, propertyUI.PropertyValue.Focused:Connect(function()
		prevNum = propertyUI.PropertyValue.Text
	end))

	table.insert(propertyChangedConnections, propertyUI.PropertyValue.FocusLost:Connect(function()
		local number = tonumber(propertyUI.PropertyValue.Text)
		if not number or number % 1 ~= 0 then
			propertyUI.PropertyValue.Text = prevNum
			return
		end
		propertyObject[indexWith] = number
		propertyUI.PropertyValue.Text = number
	end))
end

function propertyFunctions.Number(propertyObject: Instance, indexWith: string, propertyUI: typeof(gui.Templates.NumberProperty))
	local prevNum

	table.insert(propertyChangedConnections, propertyUI.PropertyValue.Focused:Connect(function()
		prevNum = propertyUI.PropertyValue.Text
	end))

	table.insert(propertyChangedConnections, propertyUI.PropertyValue.FocusLost:Connect(function()
		local number = tonumber(propertyUI.PropertyValue.Text)
		if not number then
			propertyUI.PropertyValue.Text = prevNum
			return
		end
		propertyObject[indexWith] = number
		propertyUI.PropertyValue.Text = number
	end))
end

function propertyFunctions.Text(propertyObject: Instance, indexWith: string, propertyUI: typeof(gui.Templates.TextProperty))
	table.insert(propertyChangedConnections, propertyUI.PropertyValue.FocusLost:Connect(function()
		propertyObject[indexWith] = propertyUI.PropertyValue.Text
		updatePropertiesList() -- this is to update the name indicator when the name of something gets changed
	end))
end

local function setupReferenceProperty(
	propertyObject: Instance, indexWith: string,
	propertyUI: Frame & { PropertyName: TextLabel, PropertyValue: TextButton },
	modeType: string
)
	table.insert(propertyChangedConnections, propertyUI.PropertyValue.MouseButton1Down:Connect(function()
		isObjectSelectionMode = true
		selectionModeType = modeType
		selectingPropertyObject = propertyObject
		selectingPropertyIndexWith = indexWith

		for _, property in gui.List:GetChildren() do
			local valueUi = property:FindFirstChild("PropertyValue")
			if not valueUi then continue end
			valueUi.Interactable = false
		end

		mouse.Icon = "rbxasset://SystemCursors/Cross"

		propertyUI.PropertyValue.Text = "..."

		ViewportMessages.SetMessage("Press Shift+ESC to cancel")

		plugin:Activate(true)
	end))

	table.insert(propertyChangedConnections, propertyUI.PropertyValue.MouseButton2Down:Connect(function()
		propertyObject[indexWith] = nil
		propertyUI.PropertyValue.Text = "nil"
	end))
end

function propertyFunctions.PartReference(
	propertyObject: Instance, indexWith: string,
	propertyUI: typeof(gui.Templates.PartReferenceProperty)
)
	setupReferenceProperty(propertyObject, indexWith, propertyUI, "PartReference")
end

function propertyFunctions.ElementReference(
	propertyObject: Instance, indexWith: string,
	propertyUI: typeof(gui.Templates.ElementReferenceProperty)
)
	setupReferenceProperty(propertyObject, indexWith, propertyUI, "ElementReference")
end

function propertyFunctions.ActivatorElementReference(
	propertyObject: Instance, indexWith: string,
	propertyUI: typeof(gui.Templates.ActivatorElementReferenceProperty)
)
	setupReferenceProperty(propertyObject, indexWith, propertyUI, "ActivatorElementReference")
end

function propertyFunctions.ActivatableElementReference(
	propertyObject: Instance, indexWith: string,
	propertyUI: typeof(gui.Templates.ActivateableElementReferenceProperty)
)
	setupReferenceProperty(propertyObject, indexWith, propertyUI, "ActivatableElementReference")
end

-- OBJECT SELECTION FUNCTIONALITY

local function isElement(target: Instance, validElements: {string}?): Instance?
	while target ~= workspace.EditingLevel and target.Parent do
		if target.Parent == workspace.EditingLevel.Elements then 
			local elementAttribute = target:GetAttribute("ElementType")
			if not elementAttribute then return end

			if
				selectionModeType == "ActivatorElementReference"
				and not table.find(MiscData.ActivatorElements, elementAttribute)
			then return end
			if
				selectionModeType == "ActivatableElementReference"
				and not table.find(MiscData.ActivatableElements, elementAttribute)
			then return end

			return target
		end

		target = target.Parent
	end

	return
end

local function getHover()
	local target = mouse.Target
	
	if not target then
		selectionOutline.Visible = false
		return
	end

	if selectionModeType == "PartReference" then
		return target
	elseif selectionModeType == "ElementReference" then
		return isElement(target)
	elseif selectionModeType == "ActivatorElementReference" then
		return isElement(target, MiscData.ActivatorElements)
	elseif selectionModeType == "ActivatableElementReference" then
		return isElement(target, MiscData.ActivatableElements)
	end

	return
end

function quitSelectionMode()
	isObjectSelectionMode = false
	selectionOutline.Visible = false
	plugin:Deactivate()
	updatePropertiesList()
	mouse.Icon = "rbxasset://SystemCursors/Arrow"
	ViewportMessages.SetMessage("")
end

function onClick()
	if not isObjectSelectionMode then return end

	local target = getHover()
	if not target then return end

	selectingPropertyObject[selectingPropertyIndexWith] = target
	quitSelectionMode()
end

function onMouseMove()
	if not isObjectSelectionMode then return end

	local target = getHover()
	if target then
		selectionOutline.Adornee = target
		selectionOutline.Visible = true
	else
		selectionOutline.Visible = false
	end
end

UserInputService.InputBegan:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.Escape then
		if not isObjectSelectionMode then return end
		quitSelectionMode()
	end
end)

return Properties
