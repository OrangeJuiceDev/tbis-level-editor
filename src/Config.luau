local TestService = game:GetService("TestService")
local DefaultConfig = require(script.Parent.DefaultConfig)
local configScript = TestService:FindFirstChild("TBISLE_config")
if configScript then
	return require(configScript) :: typeof(DefaultConfig)
else
	warn("ERROR LOADING TBISLE CONFIG. USING DEFAULT CONFIG INSTEAD.")
	return DefaultConfig
end
