local _, ns = ...

local EditBox = {}
ns:RegisterModule(EditBox)

-- Intent: Enter'a basınca açılan yazı kutusunu, sekmelerle aynı dilde yuvarlak ve yarı saydam
-- bir kutuya çeviriyoruz. Blizzard'ın kutusunu silmiyoruz; sadece çerçeve dokularını görünmez
-- yapıp altına kendi hapımızı çiziyoruz. Yazma, geçmiş, otomatik tamamlama, kanal başlığı gibi
-- her şey Blizzard'ın kutusunda olduğu gibi çalışmaya devam ediyor.
local FILL_TEXTURE = ns.MEDIA_PATH .. "TabFill"
local BORDER_TEXTURE = ns.MEDIA_PATH .. "TabBorder"

-- Kutu 32 piksel yüksek. 24 piksellik hap dikeyde ortalanınca "Say:" yazısı tam ortaya düşüyor.
-- Kutu chat'in 5 piksel solundan başlıyor; 4 piksel içeriden başlayınca hap mesaj yazılarının
-- sol kenarıyla hizalanıyor.
local PILL_HEIGHT = 24
local INSET_LEFT = 4
local INSET_RIGHT = 4

local FILL_COLOR = { 0.05, 0.06, 0.08, 0.72 }
local BORDER_ALPHA = 0.55

-- Blizzard'ın kutu dokuları: üçü normal çerçeve, üçü kutu odaktayken görünen parlak çerçeve.
local FRAME_SUFFIXES = { "Left", "Mid", "Right" }
local FOCUS_KEYS = { "focusLeft", "focusMid", "focusRight" }

local skins = {}

local function GetBlizzardRegions(editBox)
	local regions = {}
	local name = editBox:GetName()
	for _, suffix in ipairs(FRAME_SUFFIXES) do
		local region = name and _G[name .. suffix]
		if region then
			table.insert(regions, region)
		end
	end
	for _, key in ipairs(FOCUS_KEYS) do
		if editBox[key] then
			table.insert(regions, editBox[key])
		end
	end
	return regions
end

-- Intent: Gizlemek için Hide() yerine saydamlık kullanıyoruz. Blizzard odak çerçevesini her
-- seferinde SetShown ile açıp kapatıyor; saydamlık bu çağrılardan etkilenmediği için tek
-- seferde ayarlamak yetiyor ve Blizzard'ın kendi aç/kapa mantığına hiç karışmıyoruz.
local function SetRegionsAlpha(regions, alpha)
	for _, region in ipairs(regions) do
		region:SetAlpha(alpha)
	end
end

-- Intent: Kenar rengi o anki sohbet türünün rengi (Say beyaz, Guild yeşil, Party mavi...).
-- Rengi kendimiz hesaplamak yerine Blizzard'ın başlık yazısına ("Say:") az önce verdiği rengi
-- okuyoruz; kanal ve topluluk renkleri gibi özel durumları Blizzard zaten çözmüş oluyor.
local function UpdateBorderColor(editBox)
	local skin = skins[editBox]
	if not skin or not ns.db.styleEditBox then
		return
	end
	local r, g, b = 1, 1, 1
	if editBox.header then
		local headerR, headerG, headerB = editBox.header:GetTextColor()
		if type(headerR) == "number" and not (issecretvalue and issecretvalue(headerR)) then
			r, g, b = headerR, headerG, headerB
		end
	end
	ns.SetPiecesColor(skin.border, r, g, b, BORDER_ALPHA)
end

local function CreateSkin(editBox)
	local skin = {
		blizzard = GetBlizzardRegions(editBox),
		fill = ns.CreatePill(editBox, FILL_TEXTURE, "BACKGROUND", 1),
		border = ns.CreatePill(editBox, BORDER_TEXTURE, "BACKGROUND", 2),
	}
	ns.LayoutPill(skin.fill, editBox, PILL_HEIGHT, INSET_LEFT, INSET_RIGHT, 0)
	ns.LayoutPill(skin.border, editBox, PILL_HEIGHT, INSET_LEFT, INSET_RIGHT, 0)
	ns.SetPiecesColor(skin.fill, FILL_COLOR[1], FILL_COLOR[2], FILL_COLOR[3], FILL_COLOR[4])
	skins[editBox] = skin

	-- Intent: Sohbet türü değiştiğinde (/g, /p yazınca ya da Tab ile geçince) Blizzard başlığı
	-- UpdateHeader ile yeniden boyuyor. Hemen arkasından kenarı aynı renge çeviriyoruz.
	-- hooksecurefunc orijinal fonksiyonu değiştirmez, bittikten sonra bizimkini çağırır.
	if editBox.UpdateHeader then
		hooksecurefunc(editBox, "UpdateHeader", UpdateBorderColor)
	end
	return skin
end

-- Ok tuşlarıyla mesaj geçmişi
-- Intent: Blizzard'ın yazı kutusu daha önce gönderdiğin son 32 mesajı zaten hatırlıyor, ama
-- onlara geçmek için Alt + Yukarı/Aşağı gerekiyor; düz ok tuşları karakteri döndürüyor.
-- SetAltArrowKeyMode(false) ile ok tuşları yazı kutusuna geçiyor: Yukarı/Aşağı geçmişte
-- geziyor, Sol/Sağ imleci oynatıyor. Bu, kutunun oyun motorundaki bir ayarı; Blizzard'ın Lua
-- verisine yazmadığımız için kirlenme riski yok. Otomatik tamamlama kutusu da aynı ayarı geçici
-- olarak değiştiriyor ve kapanınca bizim değerimize dokunmadan bırakıyor.
local arrowsChanged = {}

local function ApplyArrowHistory(editBox)
	if ns.db.arrowHistory then
		editBox:SetAltArrowKeyMode(false)
		arrowsChanged[editBox] = true
	elseif arrowsChanged[editBox] then
		-- Blizzard'ın varsayılanı (şablondaki ignoreArrows="true"): ok tuşları için Alt gerekir.
		editBox:SetAltArrowKeyMode(true)
		arrowsChanged[editBox] = nil
	end
end

function EditBox:Apply()
	ns.ForEachChatFrame(function(frame)
		local editBox = frame.editBox
		if not editBox then
			return
		end

		if ns.db.styleEditBox then
			local skin = skins[editBox] or CreateSkin(editBox)
			SetRegionsAlpha(skin.blizzard, 0)
			ns.SetPiecesShown(skin.fill, true)
			ns.SetPiecesShown(skin.border, true)
			UpdateBorderColor(editBox)
		elseif skins[editBox] then
			local skin = skins[editBox]
			SetRegionsAlpha(skin.blizzard, 1)
			ns.SetPiecesShown(skin.fill, false)
			ns.SetPiecesShown(skin.border, false)
		end

		ApplyArrowHistory(editBox)
	end)
end
