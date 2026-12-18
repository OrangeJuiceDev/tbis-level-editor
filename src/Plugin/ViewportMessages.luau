local CoreGui = game:GetService("CoreGui")
local Config = require(script.Parent.Parent.Config)
local ViewportMessages = {}

if CoreGui:FindFirstChild("TBISLE_ViewportMessage") then
	CoreGui.TBISLE_ViewportMessage:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TBISLE_ViewportMessage"
screenGui.Parent = CoreGui

local text = Instance.new("TextLabel")
text.BackgroundTransparency = 1
text.Position = UDim2.fromScale(0, 0.95)
text.Size = UDim2.fromScale(1, 0.03)
text.Text = ""
text.TextColor3 = Color3.new(1, 1, 1)
text.TextScaled = true
text.TextTransparency = 0.5
text.Parent = screenGui

function ViewportMessages.SetMessage(m: string)
	text.Text =  Config.HideViewportMessages and "" or m
end

return ViewportMessages
