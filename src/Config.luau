local TestService = game:GetService("TestService")
if local configScript = TestService:FindFirstChild("TBISLE_config") then
	return require(configScript)
else
	return {}
end
