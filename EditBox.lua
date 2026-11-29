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
-- Intent: Yazarken Yukarı ok daha önce gönderdiğin mesajı kutuya geri getiriyor, Aşağı ok
-- daha yenisine dönüyor; en yeniden sonra yazmakta olduğun metin geri geliyor.
--
-- Neden geçmişi kendimiz tutuyoruz: Blizzard'ın kutusu gönderilen mesajları AddHistoryLine ile
-- kaydediyor, ama Midnight'ta düz ok tuşları o kayıtta gezmiyor (ilk denemede bu yüzden
-- çalışmadı). Bilgisayardaki Chattynator eklentisi de aynı sebeple geçmişi kendisi tutuyor.
-- Biz de AddHistoryLine'ı izleyip (hooksecurefunc, Blizzard bittikten sonra) gönderilen satırı
-- kendi listemize ekliyoruz ve ok tuşunda kutuya o satırı yazıyoruz.
--
-- Blizzard kaydı "/s Onur" gibi kanal komutuyla tutuyor; kutuya böyle yazınca Blizzard kanalı
-- Say yapıp kutuda sadece "Onur" bırakıyor, yani mesaj aynı kanala gidiyor.
--
-- Güvenlik: Kutuya eklenti kodundan yazmak Midnight'ın "chat kilidi" sırasında (gizli mesaj
-- kuralları devredeyken) Blizzard'ın gönderme koduna karışabilir; o sırada ok tuşuna dokunmuyoruz.
-- /cast gibi "güvenli komutlar" geçmişe alınmıyor; onları eklenti kodundan kutuya yazmak, o komutun
-- çalışmasını engelleyebilir.
-- SetAltArrowKeyMode(false): Ok tuşları karakteri döndürmek yerine yazı kutusuna gidiyor.
local HISTORY_LIMIT = 50

-- Geçmiş MasterChatDB.inputHistory'de (Core.lua); oyun kapanıp açılınca ve /reload sonrası da duruyor.
local function GetHistory()
	return ns.db.inputHistory
end

local historyIndex = 1
local draftText
local hookedBoxes = {}
local arrowsChanged = {}

local function IsChatLocked()
	return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
end

local function ResetHistoryPosition()
	historyIndex = #GetHistory() + 1
	draftText = nil
end

local function RememberLine(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) or text == "" then
		return
	end
	local command = text:match("^(/%S+)")
	if command and IsSecureCmd and IsSecureCmd(command) then
		return
	end
	local history = GetHistory()
	if history[#history] ~= text then
		table.insert(history, text)
		if #history > HISTORY_LIMIT then
			table.remove(history, 1)
		end
	end
	ResetHistoryPosition()
end

local function OnHistoryLineAdded(_, text)
	RememberLine(text)
end

-- Intent: /reload gibi arayüzü hemen yeniden yükleyen komutlar, Blizzard onu geçmişe eklemeye
-- fırsat bulamadan oyunu kapatabiliyor. Bu yüzden kutuda yazılı olan komutu da takip ediyoruz:
-- Blizzard gönderdiği her şeyden sonra kutuyu boşaltıyor; kutu boşalmadan oyun kapanıyorsa
-- (PLAYER_LOGOUT, /reload'da da geliyor) son yazılan komut o an geçmişe ekleniyor. Sadece "/" ile
-- başlayan komutlar; yarım bırakılmış normal mesajlar geçmişe girmiyor.
local pendingCommand

local function OnInputTextChanged(editBox)
	local text = editBox:GetText()
	if type(text) == "string" and not (issecretvalue and issecretvalue(text)) and text:match("^/%S") then
		pendingCommand = text
	else
		pendingCommand = nil
	end
end

local logoutWatcher = CreateFrame("Frame")
logoutWatcher:RegisterEvent("PLAYER_LOGOUT")
logoutWatcher:SetScript("OnEvent", function()
	if ns.db and pendingCommand then
		RememberLine(pendingCommand)
	end
end)

local function IsAutoCompleteOpenFor(editBox)
	return AutoCompleteBox and AutoCompleteBox:IsShown() and AutoCompleteBox.parent == editBox
end

local function OnHistoryKey(editBox, key)
	if key ~= "UP" and key ~= "DOWN" then
		return
	end
	local history = GetHistory()
	if not (ns.active and ns.db.arrowHistory) or #history == 0 or IsChatLocked() or IsAutoCompleteOpenFor(editBox) then
		return
	end
	if key == "UP" then
		if historyIndex > #history then
			draftText = editBox:GetText()
		end
		historyIndex = math.max(1, historyIndex - 1)
		editBox:SetText(history[historyIndex])
	elseif historyIndex <= #history then
		historyIndex = historyIndex + 1
		if historyIndex > #history then
			editBox:SetText(draftText or "")
			draftText = nil
		else
			editBox:SetText(history[historyIndex])
		end
	end
end

local function ApplyArrowHistory(editBox)
	if not hookedBoxes[editBox] then
		hookedBoxes[editBox] = true
		hooksecurefunc(editBox, "AddHistoryLine", OnHistoryLineAdded)
		editBox:HookScript("OnKeyDown", OnHistoryKey)
		editBox:HookScript("OnEditFocusLost", ResetHistoryPosition)
		editBox:HookScript("OnTextChanged", OnInputTextChanged)
		ResetHistoryPosition()
	end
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
