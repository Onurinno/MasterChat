local _, ns = ...

local Background = {}
ns:RegisterModule(Background)

-- Intent: Blizzard'ın CHAT_FRAME_TEXTURES listesindeki ilk dokuz parça: koyu arka plan ve
-- çerçeve kenarları. "ButtonFrame..." ile başlayanlar sol buton sütununa ait, onları Buttons.lua
-- yönetiyor.
local TEXTURE_SUFFIXES = {
	"Background",
	"TopLeftTexture",
	"BottomLeftTexture",
	"TopRightTexture",
	"BottomRightTexture",
	"LeftTexture",
	"RightTexture",
	"BottomTexture",
	"TopTexture",
}

local hooked = {}

-- Intent: Chat'in opaklık ayarını 0 yapmak yetmiyor; Blizzard fare üstüne gelince arka planı en az
-- %25 görünür yapıyor. Dokuyu gizlemek kesin çözüm. Blizzard'ın solma kodu yalnızca görünür
-- dokulara dokunduğu (önce IsShown kontrol ediyor) için gizli doku gizli kalıyor. Yine de başka
-- bir kod Show çağırırsa kanca onu hemen geri gizliyor.
local function OnTextureShow(texture)
	if ns.active and ns.db.hideBackground then
		texture:Hide()
	end
end

function Background:Apply()
	local hide = ns.db.hideBackground
	ns.ForEachChatFrame(function(frame)
		local frameName = frame:GetName()
		for _, suffix in ipairs(TEXTURE_SUFFIXES) do
			local texture = _G[frameName .. suffix]
			if texture then
				if not hooked[texture] then
					hooksecurefunc(texture, "Show", OnTextureShow)
					hooked[texture] = true
				end
				texture:SetShown(not hide)
			end
		end
	end)
end
