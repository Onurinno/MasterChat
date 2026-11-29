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

-- Intent: MasterChat'in kendi arka planı: köşeleri hafif yuvarlak, rengi koyu lacivert-siyah.
-- Saydamlığı ayarlardan geliyor (%0 = arka plan yok). Sekmelerle aynı dokuyu kullanıyor ki
-- köşe yuvarlaklığı aynı dilde olsun.
local BOX_TEXTURE = ns.MEDIA_PATH .. "TabFill"
local CORNER_SIZE = 8
local BOX_COLOR = { 0.03, 0.04, 0.06 }

local hooked = {}
local boxes = {}

-- Intent: Chat'in opaklık ayarını 0 yapmak yetmiyor; Blizzard fare üstüne gelince arka planı en az
-- %25 görünür yapıyor. Dokuyu gizlemek kesin çözüm. Blizzard'ın solma kodu yalnızca görünür
-- dokulara dokunduğu (önce IsShown kontrol ediyor) için gizli doku gizli kalıyor. Yine de başka
-- bir kod Show çağırırsa kanca onu hemen geri gizliyor.
local function OnTextureShow(texture)
	if ns.active and ns.db.modernBackground then
		texture:Hide()
	end
end

-- Intent: Kendi kutumuzu Blizzard'ın (gizli) arka plan dokusunun köşelerine bağlıyoruz. Blizzard
-- bu dokuyu kaydırma çubuğunu da içine alacak şekilde kendisi yeniden konumluyor; ona bağlı
-- kalınca bizim kutumuz da her pencere boyutunda Blizzard'ın arka planıyla birebir aynı yeri
-- kaplıyor. Gizli bir dokunun konumu ve boyutu hesaplanmaya devam ettiği için bağlantı çalışıyor.
local function GetBox(frame)
	local box = boxes[frame]
	if box then
		return box
	end
	box = ns.CreateBox(frame, BOX_TEXTURE, "BACKGROUND", -8)
	local target = frame.Background or _G[frame:GetName() .. "Background"] or frame
	ns.LayoutBox(box, target, CORNER_SIZE)
	boxes[frame] = box
	return box
end

function Background:Apply()
	local modern = ns.db.modernBackground
	local opacity = ns.db.backgroundOpacity
	ns.ForEachChatFrame(function(frame)
		local frameName = frame:GetName()
		for _, suffix in ipairs(TEXTURE_SUFFIXES) do
			local texture = _G[frameName .. suffix]
			if texture then
				if not hooked[texture] then
					hooksecurefunc(texture, "Show", OnTextureShow)
					hooked[texture] = true
				end
				texture:SetShown(not modern)
			end
		end

		if modern and opacity > 0 then
			local box = GetBox(frame)
			ns.SetPiecesColor(box, BOX_COLOR[1], BOX_COLOR[2], BOX_COLOR[3], opacity)
			ns.SetPiecesShown(box, true)
		elseif boxes[frame] then
			ns.SetPiecesShown(boxes[frame], false)
		end
	end)
end
